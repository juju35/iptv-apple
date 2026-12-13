#if os(tvOS)
import SwiftUI
import UIKit

/// Apple TV poster grid backed by a `UICollectionView`: cell reuse and prefetching keep scrolling smooth
/// through catalogues of thousands of titles, where SwiftUI grids crawled. Each cell hosts Home's own
/// `PosterCard` (same size, look and focus as Home's rows; the system's `TVPosterView` drew them larger).
/// Continue Watching and Favorites are horizontal sections of the same collection view (a hosted SwiftUI
/// header couldn't size itself).
struct TVPosterGrid<Chips: View>: UIViewControllerRepresentable {
    @EnvironmentObject private var store: AppStore
    let items: [MediaItem]
    let continueWatching: [ContinueWatchingEntry]
    let favorites: [MediaItem]
    let onSelect: (MediaItem) -> Void
    /// "See All" at the end of Continue Watching or My List (their first six only, as on Home).
    let onSeeAll: (TVPosterGridController.Section) -> Void
    @ViewBuilder let chips: () -> Chips

    func makeUIViewController(context: Context) -> TVPosterGridController {
        TVPosterGridController()
    }

    func updateUIViewController(_ controller: TVPosterGridController, context: Context) {
        controller.onSelect = onSelect
        controller.onSeeAll = onSeeAll
        controller.store = store
        // A hosting configuration doesn't inherit the environment: hand the store over.
        controller.update(.init(items: items, continueWatching: continueWatching, favorites: favorites,
                                favoriteIDs: Set(store.favoriteIDs)),
                          chips: AnyView(chips().environmentObject(store)))
    }
}

final class TVPosterGridController: UIViewController, UICollectionViewDelegate,
    UICollectionViewDataSourcePrefetching {
    struct Content {
        var items: [MediaItem] = []
        var continueWatching: [ContinueWatchingEntry] = []
        var favorites: [MediaItem] = []
        var favoriteIDs: Set<String> = []
    }

    enum Section: Int, Hashable { case chips, continueWatching, favorites, posters }
    private struct Row: Hashable {
        let section: Section
        let id: String
    }

    var onSelect: (MediaItem) -> Void = { _ in }
    var onSeeAll: (Section) -> Void = { _ in }
    /// Handed to the hosted posters: a hosting configuration doesn't inherit the environment.
    var store: AppStore?

    private var content = Content()
    private var itemsByID: [String: MediaItem] = [:]
    private var progressByID: [String: PlaybackProgress] = [:]
    private var chips = AnyView(EmptyView())
    private var collectionView: UICollectionView!
    private var dataSource: UICollectionViewDiffableDataSource<Section, Row>!

    private static let posterSize = CGSize(width: Theme.posterWidth, height: Theme.posterWidth / Theme.posterAspect)
    private static let titleKind = "title"
    private static let chipsRow = Row(section: .chips, id: "chips")
    /// The "See All" tile's id in a row (not an item id: those are `<provider>-<kind>-<id>`).
    private static let seeAllID = "#see-all"
    /// Titles shown in Continue Watching and My List before the "See All" tile.
    private static let rowLimit = rowPreviewCount

    override func viewDidLoad() {
        super.viewDidLoad()
        collectionView = UICollectionView(frame: view.bounds, collectionViewLayout: layout())
        collectionView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        collectionView.backgroundColor = .clear
        collectionView.delegate = self
        collectionView.prefetchDataSource = self
        collectionView.remembersLastFocusedIndexPath = true
        view.addSubview(collectionView)

        let chipsRegistration = UICollectionView.CellRegistration<UICollectionViewCell, Row> { [weak self] cell, _, _ in
            guard let self else { return }
            cell.contentConfiguration = UIHostingConfiguration { self.chips }.margins(.all, 0)
        }
        let posterRegistration = UICollectionView.CellRegistration<UICollectionViewCell, Row> { [weak self] cell, _, row in
            guard let self, let store else { return }
            cell.contentConfiguration = UIHostingConfiguration { self.poster(for: row).environmentObject(store) }
                .margins(.all, 0)
        }
        let titleRegistration = UICollectionView.SupplementaryRegistration<UICollectionViewCell>(
            elementKind: Self.titleKind
        ) { [weak self] view, _, indexPath in
            let section = self?.dataSource.sectionIdentifier(for: indexPath.section)
            let title = section == .continueWatching
                ? String(localized: "Continue Watching") : String(localized: "My List")
            view.contentConfiguration = UIHostingConfiguration {
                Text(title).font(.title3.weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading)
            }
            .margins(.all, 0)
        }
        dataSource = UICollectionViewDiffableDataSource(collectionView: collectionView) { view, indexPath, row in
            if row.section == .chips {
                return view.dequeueConfiguredReusableCell(using: chipsRegistration, for: indexPath, item: row)
            }
            return view.dequeueConfiguredReusableCell(using: posterRegistration, for: indexPath, item: row)
        }
        dataSource.supplementaryViewProvider = { view, _, indexPath in
            view.dequeueConfiguredReusableSupplementary(using: titleRegistration, for: indexPath)
        }
    }

    func update(_ new: Content, chips: AnyView) {
        loadViewIfNeeded()
        self.chips = chips
        let old = content
        content = new
        for item in new.items + new.favorites + new.continueWatching.map(\.item) {
            itemsByID[item.id] = item
        }
        progressByID = Dictionary(new.continueWatching.map { ($0.item.id, $0.progress) },
                                  uniquingKeysWith: { first, _ in first })

        var snapshot = dataSource.snapshot()
        let structureChanged = snapshot.numberOfSections == 0
            || new.items.map(\.id) != old.items.map(\.id)
            || new.continueWatching.map(\.id) != old.continueWatching.map(\.id)
            || new.favorites.map(\.id) != old.favorites.map(\.id)
        if structureChanged {
            snapshot = NSDiffableDataSourceSnapshot()
            // Always the same sections, Continue Watching and My List left empty in a list: removing those sideways
            // rows (Movies, where they had titles) left the focus stuck on the chips, down no longer reached the posters.
            snapshot.appendSections([.chips, .continueWatching, .favorites, .posters])
            snapshot.appendItems([Self.chipsRow], toSection: .chips)
            append(new.continueWatching.map(\.item.id), to: .continueWatching, seeAll: true, in: &snapshot)
            append(new.favorites.map(\.id), to: .favorites, seeAll: true, in: &snapshot)
            append(new.items.map(\.id), to: .posters, in: &snapshot)
        } else {
            if new.favoriteIDs != old.favoriteIDs {
                snapshot.reconfigureItems(snapshot.itemIdentifiers.filter { $0.section != .chips })
            }
            // The chips follow their selection.
            snapshot.reconfigureItems([Self.chipsRow])
        }
        dataSource.apply(snapshot, animatingDifferences: false)
    }

    /// Home's poster (or "See All" tile) for a row, as a SwiftUI button that takes the focus itself.
    @ViewBuilder
    private func poster(for row: Row) -> some View {
        if row.id == Self.seeAllID {
            SeeAllTile(width: Self.posterSize.width) { [weak self] in self?.onSeeAll(row.section) }
        } else if let item = itemsByID[row.id] {
            let progress = row.section == .continueWatching ? progressByID[row.id] : nil
            Button { [weak self] in self?.onSelect(item) } label: {
                PosterCard(item: item, progress: progress?.fraction, subtitle: progress?.episodeLabel,
                           width: Self.posterSize.width)
            }
            .lockupButtonStyle()
            .favoriteContextMenu(item, inContinueWatching: row.section == .continueWatching)
        }
    }

    private func append(_ ids: [String], to section: Section, seeAll: Bool = false,
                        in snapshot: inout NSDiffableDataSourceSnapshot<Section, Row>) {
        guard !ids.isEmpty else { return }
        // Duplicate ids would crash the diffable data source.
        var seen = Set<String>()
        var unique = ids.filter { seen.insert($0).inserted }
        // Only for a row longer than what it shows.
        if seeAll, unique.count > Self.rowLimit { unique = Array(unique.prefix(Self.rowLimit)) + [Self.seeAllID] }
        snapshot.appendItems(unique.map { Row(section: section, id: $0) }, toSection: section)
    }

    // MARK: Layout

    private func layout() -> UICollectionViewCompositionalLayout {
        let configuration = UICollectionViewCompositionalLayoutConfiguration()
        // The gap between sections is each section's top inset: an empty section takes no room.
        configuration.interSectionSpacing = 0
        return UICollectionViewCompositionalLayout(sectionProvider: { [weak self] index, environment in
            let section = self?.dataSource.sectionIdentifier(for: index)
            return switch section {
            case .chips: Self.chipsSection()
            case .continueWatching where self?.content.continueWatching.isEmpty ?? true: Self.emptyRowSection()
            case .favorites where self?.content.favorites.isEmpty ?? true: Self.emptyRowSection()
            case .continueWatching, .favorites: Self.rowSection()
            default: Self.gridSection(width: environment.container.effectiveContentSize.width)
            }
        }, configuration: configuration)
    }

    private static let inset: CGFloat = 40
    /// The gap above a row or the grid (50, the former spacing between sections, plus their own 20).
    private static let sectionTop: CGFloat = 70
    private static var cellSize: NSCollectionLayoutSize {
        .init(widthDimension: .absolute(posterSize.width), heightDimension: .absolute(posterSize.height + 90))
    }

    private static func chipsSection() -> NSCollectionLayoutSection {
        let size = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1), heightDimension: .absolute(110))
        let section = NSCollectionLayoutSection(group: .horizontal(layoutSize: size, subitems: [.init(layoutSize: size)]))
        section.contentInsets.top = 20
        return section
    }

    /// Continue Watching and Favorites: one horizontal row under a title.
    private static func rowSection() -> NSCollectionLayoutSection {
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: cellSize, subitems: [.init(layoutSize: cellSize)])
        let section = NSCollectionLayoutSection(group: group)
        section.orthogonalScrollingBehavior = .continuous
        section.interGroupSpacing = LockupMetrics.rowSpacing
        section.contentInsets = NSDirectionalEdgeInsets(top: sectionTop, leading: inset, bottom: 0, trailing: inset)
        let title = NSCollectionLayoutBoundarySupplementaryItem(
            layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .absolute(50)),
            elementKind: titleKind, alignment: .top)
        title.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: inset, bottom: 0, trailing: inset)
        section.boundarySupplementaryItems = [title]
        return section
    }

    /// Continue Watching or My List with nothing to show (in a list): no title, no room, but still a sideways row,
    /// so its section keeps the same kind.
    private static func emptyRowSection() -> NSCollectionLayoutSection {
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: cellSize, subitems: [.init(layoutSize: cellSize)])
        let section = NSCollectionLayoutSection(group: group)
        section.orthogonalScrollingBehavior = .continuous
        return section
    }

    private static func gridSection(width: CGFloat) -> NSCollectionLayoutSection {
        let spacing = LockupMetrics.gridSpacing
        let columns = max(1, Int((width - 2 * inset + spacing) / (posterSize.width + spacing)))
        let group = NSCollectionLayoutGroup.horizontal(
            layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: cellSize.heightDimension),
            repeatingSubitem: NSCollectionLayoutItem(layoutSize: cellSize), count: columns)
        group.interItemSpacing = .fixed(spacing)
        let section = NSCollectionLayoutSection(group: group)
        section.interGroupSpacing = LockupMetrics.gridRowSpacing
        section.contentInsets = NSDirectionalEdgeInsets(top: sectionTop, leading: inset, bottom: 60, trailing: inset)
        return section
    }

    private func item(at indexPath: IndexPath) -> MediaItem? {
        guard let row = dataSource.itemIdentifier(for: indexPath), row.section != .chips,
              let item = itemsByID[row.id] else { return nil }
        return item
    }

    // MARK: UICollectionViewDelegate

    func collectionView(_ collectionView: UICollectionView, canFocusItemAt indexPath: IndexPath) -> Bool {
        // The hosted SwiftUI buttons (chips, posters) take the focus, not their cells.
        false
    }

    // MARK: Prefetching

    func collectionView(_ collectionView: UICollectionView, prefetchItemsAt indexPaths: [IndexPath]) {
        ImageLoader.shared.prefetch(indexPaths.compactMap { item(at: $0)?.posterURL })
    }
}

#endif
