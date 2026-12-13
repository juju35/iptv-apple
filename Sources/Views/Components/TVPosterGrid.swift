#if os(tvOS)
import SwiftUI
import UIKit

/// Apple TV poster grid backed by a `UICollectionView`: cell reuse and prefetching keep scrolling smooth
/// through catalogues of thousands of titles, where SwiftUI grids crawled. Each cell hosts Home's own
/// `PosterCard` (same size, look and focus as Home's rows; the system's `TVPosterView` drew them larger).
/// Continue Watching and Favorites are horizontal sections of the same collection view (a hosted SwiftUI
/// header couldn't size itself).
struct TVPosterGrid: UIViewControllerRepresentable {
    @EnvironmentObject private var store: AppStore
    let items: [MediaItem]
    let continueWatching: [ContinueWatchingEntry]
    let favorites: [MediaItem]
    let onSelect: (MediaItem) -> Void
    /// "See All" at the end of Continue Watching or My List (their first six only, as on Home).
    let onSeeAll: (TVPosterGridController.Section) -> Void

    func makeUIViewController(context: Context) -> TVPosterGridController {
        TVPosterGridController()
    }

    func updateUIViewController(_ controller: TVPosterGridController, context: Context) {
        controller.onSelect = onSelect
        controller.onSeeAll = onSeeAll
        controller.store = store
        // A hosting configuration doesn't inherit the environment: hand the store over.
        controller.update(.init(items: items, continueWatching: continueWatching, favorites: favorites,
                                favoriteIDs: Set(store.favoriteIDs)))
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

    enum Section: Int, Hashable { case continueWatching, favorites, posters }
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
    private var collectionView: UICollectionView!
    private var dataSource: UICollectionViewDiffableDataSource<Section, Row>!

    private static let posterSize = CGSize(width: Theme.posterWidth, height: Theme.posterWidth / Theme.posterAspect)
    private static let titleKind = "title"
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
        // No memory of the last focused position: after a list replaced the whole catalog it pointed at a poster
        // that was gone, and the focus no longer entered the grid.
        collectionView.remembersLastFocusedIndexPath = false
        view.addSubview(collectionView)

        // The cells take the focus themselves, the UIKit way: SwiftUI buttons inside them lost it each time a
        // list rebuilt the grid (the focus no longer entered it). Their look follows the cell's focus.
        let posterRegistration = UICollectionView.CellRegistration<UICollectionViewCell, Row> { [weak self] cell, _, row in
            cell.configurationUpdateHandler = { [weak self] cell, state in
                guard let self, let store else { return }
                cell.layer.zPosition = state.isFocused ? 1 : 0
                cell.contentConfiguration = UIHostingConfiguration {
                    self.poster(for: row, isFocused: state.isFocused).environmentObject(store)
                }
                .margins(.all, 0)
            }
            cell.setNeedsUpdateConfiguration()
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
            view.dequeueConfiguredReusableCell(using: posterRegistration, for: indexPath, item: row)
        }
        dataSource.supplementaryViewProvider = { view, _, indexPath in
            view.dequeueConfiguredReusableSupplementary(using: titleRegistration, for: indexPath)
        }
    }

    func update(_ new: Content) {
        loadViewIfNeeded()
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
            append(new.continueWatching.map(\.item.id), to: .continueWatching, seeAll: true, in: &snapshot)
            append(new.favorites.map(\.id), to: .favorites, seeAll: true, in: &snapshot)
            append(new.items.map(\.id), to: .posters, in: &snapshot)
        } else if new.favoriteIDs != old.favoriteIDs {
            snapshot.reconfigureItems(snapshot.itemIdentifiers)
        }
        dataSource.apply(snapshot, animatingDifferences: false)
        // Another list (or search): back to the top of the grid.
        if !old.items.isEmpty, new.items.map(\.id) != old.items.map(\.id) {
            collectionView.setContentOffset(CGPoint(x: 0, y: -collectionView.adjustedContentInset.top), animated: false)
        }
    }

    /// Home's poster (or the "See All" tile) for a row, lifted while its cell has the focus.
    @ViewBuilder
    private func poster(for row: Row, isFocused: Bool) -> some View {
        Group {
            if row.id == Self.seeAllID {
                GridSeeAllTile(width: Self.posterSize.width)
            } else if let item = itemsByID[row.id] {
                let progress = row.section == .continueWatching ? progressByID[row.id] : nil
                PosterCard(item: item, progress: progress?.fraction, subtitle: progress?.episodeLabel,
                           width: Self.posterSize.width)
            }
        }
        .scaleEffect(isFocused ? 1.1 : 1)
        .shadow(color: .black.opacity(isFocused ? 0.5 : 0), radius: isFocused ? 18 : 0, y: isFocused ? 12 : 0)
        .animation(.easeOut(duration: 0.18), value: isFocused)
    }

    private func append(_ ids: [String], to section: Section, seeAll: Bool = false,
                        in snapshot: inout NSDiffableDataSourceSnapshot<Section, Row>) {
        guard !ids.isEmpty else { return }
        snapshot.appendSections([section])
        // Duplicate ids would crash the diffable data source.
        var seen = Set<String>()
        var unique = ids.filter { seen.insert($0).inserted }
        // Only for a row longer than what it shows.
        if seeAll, unique.count > Self.rowLimit { unique = Array(unique.prefix(Self.rowLimit)) + [Self.seeAllID] }
        snapshot.appendItems(unique.map { Row(section: section, id: $0) })
    }

    // MARK: Layout

    private func layout() -> UICollectionViewCompositionalLayout {
        let configuration = UICollectionViewCompositionalLayoutConfiguration()
        configuration.interSectionSpacing = 50
        return UICollectionViewCompositionalLayout(sectionProvider: { [weak self] index, environment in
            switch self?.dataSource.sectionIdentifier(for: index) {
            case .continueWatching, .favorites: Self.rowSection()
            default: Self.gridSection(width: environment.container.effectiveContentSize.width)
            }
        }, configuration: configuration)
    }

    private static let inset: CGFloat = 40
    private static var cellSize: NSCollectionLayoutSize {
        .init(widthDimension: .absolute(posterSize.width), heightDimension: .absolute(posterSize.height + 90))
    }

    /// Continue Watching and Favorites: one horizontal row under a title.
    private static func rowSection() -> NSCollectionLayoutSection {
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: cellSize, subitems: [.init(layoutSize: cellSize)])
        let section = NSCollectionLayoutSection(group: group)
        section.orthogonalScrollingBehavior = .continuous
        section.interGroupSpacing = LockupMetrics.rowSpacing
        section.contentInsets = NSDirectionalEdgeInsets(top: 20, leading: inset, bottom: 0, trailing: inset)
        let title = NSCollectionLayoutBoundarySupplementaryItem(
            layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .absolute(50)),
            elementKind: titleKind, alignment: .top)
        title.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: inset, bottom: 0, trailing: inset)
        section.boundarySupplementaryItems = [title]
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
        section.contentInsets = NSDirectionalEdgeInsets(top: 20, leading: inset, bottom: 60, trailing: inset)
        return section
    }

    private func item(at indexPath: IndexPath) -> MediaItem? {
        guard let row = dataSource.itemIdentifier(for: indexPath),
              let item = itemsByID[row.id] else { return nil }
        return item
    }

    // MARK: UICollectionViewDelegate

    func collectionView(_ collectionView: UICollectionView, canFocusItemAt indexPath: IndexPath) -> Bool {
        true
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard let row = dataSource.itemIdentifier(for: indexPath) else { return }
        if row.id == Self.seeAllID {
            onSeeAll(row.section)
        } else if let item = itemsByID[row.id] {
            onSelect(item)
        }
    }

    /// Long press: add to / remove from My List, and in Continue Watching, drop the title from it.
    func collectionView(_ collectionView: UICollectionView, contextMenuConfigurationForItemsAt indexPaths: [IndexPath],
                        point: CGPoint) -> UIContextMenuConfiguration? {
        guard let path = indexPaths.first, let row = dataSource.itemIdentifier(for: path), row.id != Self.seeAllID,
              let item = itemsByID[row.id], let store else { return nil }
        return UIContextMenuConfiguration(actionProvider: { _ in
            let isFavorite = store.isFavorite(item)
            var actions = [
                UIAction(title: isFavorite ? String(localized: "Remove from My List") : String(localized: "Add to My List"),
                         image: UIImage(systemName: isFavorite ? "checkmark" : "plus")) { _ in
                    store.toggleFavorite(item)
                },
            ]
            if row.section == .continueWatching {
                actions.append(UIAction(title: String(localized: "Remove from Continue Watching"),
                                        image: UIImage(systemName: "xmark.circle"), attributes: .destructive) { _ in
                    store.removeFromContinueWatching(item)
                })
            }
            return UIMenu(children: actions)
        })
    }

    // MARK: Prefetching

    func collectionView(_ collectionView: UICollectionView, prefetchItemsAt indexPaths: [IndexPath]) {
        ImageLoader.shared.prefetch(indexPaths.compactMap { item(at: $0)?.posterURL })
    }
}

/// The "See All" tile drawn for a grid cell, which takes the focus itself (`SeeAllTile` is a button).
private struct GridSeeAllTile: View {
    let width: CGFloat

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.accent.opacity(0.55), Theme.surface],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(spacing: 14) {
                Image(systemName: "square.grid.2x2.fill")
                    .font(.system(size: width * 0.2))
                Text("See All")
                    .font(.callout.weight(.semibold))
            }
            .foregroundStyle(.white)
        }
        .frame(width: width, height: width / Theme.posterAspect)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous))
    }
}

#endif
