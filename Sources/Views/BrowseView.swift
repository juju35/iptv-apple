import SwiftUI

/// Grid browser for a media kind, with category filter and search.
struct BrowseView: View {
    @EnvironmentObject private var store: AppStore
    let kind: MediaKind
    let title: String

    @State private var selectedCategory: String?
    @State private var search = ""
    @State private var selectedItem: MediaItem?
    /// Continue Watching or My List opened whole.
    @State private var seeAll: HomeRow?

    /// Recomputed only when their inputs change: every store update re-renders this view, and filtering
    /// thousands of movies on each one weighed on scrolling.
    @State private var filtered: [MediaItem] = []
    @State private var categoryOptions: [ChipOption<String?>] = []

    private struct Inputs: Hashable {
        let category: String?
        let count: Int
        let firstID: String?
        let lastID: String?
        let categoryCount: Int
    }

    private var inputs: Inputs {
        let items = store.items(for: kind)
        return Inputs(category: selectedCategory, count: items.count, firstID: items.first?.id,
                      lastID: items.last?.id, categoryCount: store.categories(for: kind).count)
    }

    private func categoryItems() -> [MediaItem] {
        let items = store.items(for: kind)
        guard let selectedCategory else { return items }
        return items.filter { $0.belongs(to: selectedCategory) }
    }

    /// "All" then the categories that still have items once filters apply.
    private func computeCategoryOptions() -> [ChipOption<String?>] {
        let used = Set(store.items(for: kind).flatMap(\.categoryIds))
        return [ChipOption(id: nil, title: String(localized: "All"))]
            + store.categories(for: kind).filter { used.contains($0.id) }
                .map { ChipOption(id: Optional($0.id), title: $0.name) }
    }

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: Theme.posterWidth, maximum: Theme.posterWidth * 1.4),
                  spacing: LockupMetrics.gridSpacing)]
    }

    private func cell(_ item: MediaItem) -> some View {
        Button { selectedItem = item } label: {
            PosterCard(item: item)
        }
        .lockupButtonStyle()
        .favoriteContextMenu(item)
    }

    #if !os(tvOS)
    private var posterGrid: some View {
        LazyVGrid(columns: columns, spacing: LockupMetrics.gridRowSpacing) {
            ForEach(filtered) { cell($0) }
        }
    }
    #endif

    /// Started movies / series and favorites first, unless the user is narrowing the list down.
    private var header: some View {
        VStack(alignment: .leading, spacing: 22) {
            SectionHeader(title: title, section: kind == .movie ? .movies : .series)
            CategoryChips(options: categoryOptions, selection: $selectedCategory)
            if search.isEmpty && selectedCategory == nil {
                let started = store.continueWatching(kind)
                ContinueWatchingRow(entries: started,
                                    onSeeAll: { seeAll = .continueWatching(started.map(\.item), kind: kind) },
                                    onSelect: { selectedItem = $0 })
                let favorites = store.favorites(kind)
                if !favorites.isEmpty {
                    MediaRow(title: String(localized: "My List"), items: favorites,
                             onSeeAll: { seeAll = .myList(favorites, kind: kind) },
                             onSelect: { selectedItem = $0 })
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        #if os(tvOS)
        // The lists in a column beside the posters, as in Live TV. The posters are a UIKit collection view:
        // SwiftUI grids crawled through thousands of them on Apple TV.
        let isNarrowed = !search.isEmpty || selectedCategory != nil
        HStack(spacing: 0) {
            CategorySidebar(options: categoryOptions, selection: $selectedCategory)
                .frame(width: Theme.sidebarWidth)
                .focusSection()
            Divider().overlay(.white.opacity(0.08))
            TVPosterGrid(items: filtered, continueWatching: isNarrowed ? [] : store.continueWatching(kind),
                         favorites: isNarrowed ? [] : store.favorites(kind), onSelect: { selectedItem = $0 },
                         onSeeAll: { section in
                             seeAll = section == .continueWatching
                                 ? .continueWatching(store.continueWatching(kind).map(\.item), kind: kind)
                                 : .myList(store.favorites(kind), kind: kind)
                         })
                .focusSection()
        }
        .ignoresSafeArea(edges: .bottom)
        #else
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                posterGrid
                    .padding(.horizontal)
            }
            .padding(.vertical)
        }
        #endif
    }

    var body: some View {
        NavigationStack {
            content
            .background(SectionBackdrop())
            .tabScreenTitle(title)
            .providerToolbar()
            .modifier(BrowseSearch(text: $search))
            .detailPresentation(item: $selectedItem) { item in
                MediaDetailView(item: item)
            }
            .navigationDestination(item: $seeAll) { row in
                HomeListGrid(row: row) { selectedItem = $0 }
            }
            // The search isn't an input: options and the unsearched list don't change while typing.
            .onChange(of: inputs, initial: true) {
                if search.isEmpty { filtered = categoryItems() }
                categoryOptions = computeCategoryOptions()
            }
            .onChange(of: search) {
                if search.isEmpty { filtered = categoryItems() }
            }
            .task(id: [AnyHashable(inputs), AnyHashable(search)]) {
                guard !search.isEmpty else { return }
                if let found = await SearchDebounce.results(categoryItems(), matching: search) { filtered = found }
            }
            .task(id: filtered.count) {
                // Screenshot mode: `-demoScreen detail` opens the first series.
                if Demo.isOn, Demo.screen == .detail, kind == .series, selectedItem == nil {
                    selectedItem = filtered.first
                }
            }
        }
    }
}

/// Searches once the typing pauses, off the main thread: searching the whole catalog at every
/// character made typing lag. Nil when a newer search replaced this one (its task was cancelled).
enum SearchDebounce {
    static let delay = Duration.milliseconds(300)

    static func results(_ items: [MediaItem], matching query: String, limit: Int? = nil) async -> [MediaItem]? {
        try? await Task.sleep(for: delay)
        guard !Task.isCancelled else { return nil }
        let found = await MediaSearch.results(items, matching: query, limit: limit)
        return Task.isCancelled ? nil : found
    }
}

/// iPhone and iPad: a magnifying glass in the toolbar opens the field at the bottom, over the keyboard, with a
/// button to close it (like the system's apps). The iOS app running on a Mac ("Designed for iPad") gets a plain
/// field pinned above the content: activating `UISearchController` inside the tab view crashes in UIKit there
/// ("Accessing the focus system through UIScreen is no longer supported"). The Mac app keeps the system's search.
struct BrowseSearch: ViewModifier {
    @Binding var text: String

    func body(content: Content) -> some View {
        #if os(iOS)
        if ProcessInfo.processInfo.isiOSAppOnMac {
            content.safeAreaInset(edge: .top) { InlineSearchField(text: $text).background(Theme.background) }
        } else {
            content.modifier(ButtonSearch(text: $text))
        }
        #elseif os(tvOS)
        // Apple TV searches from its own tab (SearchView): no keyboard over every list.
        content
        #else
        content
            .searchable(text: $text)
            .modifier(ClearingSearchDropsFocus(text: $text))
        #endif
    }
}

#if os(iOS)
/// The search button and, once tapped, the bottom search bar with the keyboard. The bar stays while a search is
/// shown (the keyboard put away); it goes with its close button, or when the keyboard goes with nothing typed.
private struct ButtonSearch: ViewModifier {
    @Binding var text: String
    @State private var isPresented = false
    @FocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: open) {
                        Image(systemName: "magnifyingglass")
                    }
                    .accessibilityLabel("Search")
                }
            }
            .safeAreaInset(edge: .bottom) {
                if isPresented {
                    BottomSearchBar(text: $text, isFocused: $isFocused, onClose: close)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .onChange(of: isFocused) { _, focused in
                if !focused && text.isEmpty { withAnimation(.snappy) { isPresented = false } }
            }
    }

    /// Shows the bar, which takes the focus once in place (`BottomSearchBar`); already shown, focuses it again.
    private func open() {
        if isPresented {
            isFocused = true
        } else {
            withAnimation(.snappy) { isPresented = true }
        }
    }

    private func close() {
        text = ""
        isFocused = false
        withAnimation(.snappy) { isPresented = false }
    }
}

/// The field in a capsule and the round close button beside it, over the keyboard.
private struct BottomSearchBar: View {
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Theme.textSecondary)
                TextField("Search", text: $text)
                    .focused(isFocused)
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                if !text.isEmpty {
                    Button { text = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 16)
            .frame(height: Self.height)
            .searchBarBackground(in: .capsule)

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.title3.weight(.medium))
                    .frame(width: Self.height, height: Self.height)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .searchBarBackground(in: .circle)
            .accessibilityLabel("Close search")
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        // In place: focusing the field while the bar was still being inserted did nothing.
        .onAppear { isFocused.wrappedValue = true }
    }

    private static let height: CGFloat = 48
}

private extension View {
    /// Liquid Glass where available, the app's surface before.
    @ViewBuilder
    func searchBarBackground(in shape: some Shape) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular.interactive(), in: shape)
        } else {
            background(Theme.surface, in: shape)
        }
    }
}
#endif

#if os(iOS)
/// Search field that doesn't go through `UISearchController`. Its clear button also drops
/// the focus, like `ClearingSearchDropsFocus` does for the system field.
private struct InlineSearchField: View {
    @Binding var text: String
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Theme.textSecondary)
            TextField("Search", text: $text)
                .focused($isFocused)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !text.isEmpty {
                Button {
                    text = ""
                    isFocused = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.surface, in: .rect(cornerRadius: Theme.cardCornerRadius))
        .padding(.horizontal)
        .padding(.vertical, 8)
    }
}
#endif

#if os(macOS)
/// Unfocuses the search field when its clear (×) button empties it, so the keyboard
/// doesn't come back. Backspacing the last character keeps the focus: only a jump from
/// several characters to none counts as clearing.
private struct ClearingSearchDropsFocus: ViewModifier {
    @Binding var text: String
    @FocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        content
            .searchFocused($isFocused)
            .onChange(of: text) { oldValue, newValue in
                if newValue.isEmpty && oldValue.count > 1 {
                    isFocused = false
                }
            }
    }
}
#endif
