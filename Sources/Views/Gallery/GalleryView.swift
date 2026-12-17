import SwiftUI

/// The home screen: headline market numbers, both five-colour floor rows, the value-pick
/// switch and the atlas grid. Everything on it is a read-only view of public data.
struct GalleryView: View {
    @EnvironmentObject private var market: MarketStore

    @State private var filters = GalleryFilters()
    @State private var rows: [GalleryRow] = []
    @State private var visible = 90
    @State private var detail: TokenRecord?
    @State private var shareSheet = false

    private var rebuildKey: String {
        [
            String(filters.avatar?.rawValue ?? -1),
            String(filters.netlist?.rawValue ?? -1),
            String(filters.listedOnly),
            String(filters.highNAND),
            String(filters.valuePicks),
            filters.sort.rawValue,
            filters.query,
            String(market.snapshot?.fetchedAt.timeIntervalSince1970 ?? 0)
        ].joined(separator: "|")
    }

    private let columns = [GridItem(.adaptive(minimum: 104, maximum: 168), spacing: 8)]

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    statsStrip
                    floorsSection
                    pickSection
                    searchRow
                    countLine
                    grid
                    if visible < rows.count {
                        loadMore
                    } else if !rows.isEmpty {
                        Text("End of the list")
                            .font(Theme.text(10.5))
                            .foregroundStyle(Theme.dim)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    footer
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 24)
            }
            .refreshable {
                await market.refresh(force: true)
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .task {
            if market.snapshot == nil { await market.refresh() }
        }
        .task(id: rebuildKey) {
            rebuild()
        }
        .sheet(item: $detail) { token in
            TokenDetailView(token: token, listing: market.listing(token.id))
                .environmentObject(market)
                .appAppearance()
        }
        .sheet(isPresented: $shareSheet) {
            FloorBoardSheet()
                .environmentObject(market)
                .appAppearance()
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 9) {
            Image("BrandIcon")
                .resizable()
                .frame(width: 32, height: 32)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                )

            VStack(alignment: .leading, spacing: 1) {
                Text("Tape NFT")
                    .font(Theme.display(17, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                Text("TapeCode-Test1 · X Layer · 7,000 avatars")
                    .font(Theme.text(9.5, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 4)

            Button {
                shareSheet = true
                Haptics.tap()
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.ink2)
                    .frame(width: 34, height: 34)
                    .background(RoundedRectangle(cornerRadius: 17).fill(Theme.card))
                    .overlay(RoundedRectangle(cornerRadius: 17).stroke(Theme.line, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Share the floor board"))

            FollowButton(compact: true)
            ThemeToggleButton()
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    // MARK: - Stats

    private var statsStrip: some View {
        HStack(spacing: 7) {
            StatTile(title: String(localized: "Floor"),
                     value: market.stats.map { Fmt.okb($0.floor) } ?? "—",
                     tint: Theme.accent2)
            StatTile(title: String(localized: "Listed"),
                     value: market.stats.map { Fmt.count($0.listed) } ?? "—",
                     caption: market.stats.map { String(format: String(localized: "of %@"), Fmt.count($0.supply)) })
            StatTile(title: String(localized: "Listing rate"),
                     value: market.stats.map { Fmt.percent($0.listingRate) } ?? "—",
                     tint: Theme.up)
            StatTile(title: String(localized: "Top offer"),
                     value: market.stats.map { Fmt.okb($0.offer) } ?? "—")
        }
        .overlay(alignment: .bottomTrailing) {
            if market.isLoading {
                ProgressView()
                    .controlSize(.mini)
                    .offset(x: 2, y: 14)
            }
        }
    }

    // MARK: - Five-colour floors

    private var floorsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Avatar floors")
                .font(Theme.text(10.5, weight: .bold))
                .foregroundStyle(Theme.muted)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    FilterChip(title: String(localized: "All"),
                               detail: market.stats.map { Fmt.okb($0.floor) },
                               isOn: filters.avatar == nil) {
                        filters.avatar = nil
                        Haptics.select()
                    }
                    ForEach(Tier.displayOrder) { tier in
                        FilterChip(title: tier.avatarName,
                                   detail: market.floor(tier).map { Fmt.okb($0) } ?? "—",
                                   isOn: filters.avatar == tier,
                                   tint: Theme.tier(tier)) {
                            if filters.avatar == tier {
                                filters.avatar = nil
                            } else {
                                filters.avatar = tier
                            }
                            Haptics.select()
                        }
                    }
                }
                .padding(.horizontal, 1)
            }

            Text("Netlist floors")
                .font(Theme.text(10.5, weight: .bold))
                .foregroundStyle(Theme.muted)
                .padding(.top, 2)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    FilterChip(title: String(localized: "All"),
                               detail: nil,
                               isOn: filters.netlist == nil) {
                        filters.netlist = nil
                        Haptics.select()
                    }
                    ForEach(Tier.displayOrder) { tier in
                        FilterChip(title: tier.netlistName,
                                   detail: market.netlistFloor(tier).map { Fmt.okb($0) } ?? "—",
                                   isOn: filters.netlist == tier,
                                   tint: Theme.tier(tier)) {
                            if filters.netlist == tier {
                                filters.netlist = nil
                            } else {
                                filters.netlist = tier
                            }
                            Haptics.select()
                        }
                    }
                }
                .padding(.horizontal, 1)
            }
        }
    }

    // MARK: - Value picks & toggles

    private var pickSection: some View {
        VStack(spacing: 8) {
            Button {
                filters.valuePicks.toggle()
                if filters.valuePicks { filters.listedOnly = true }
                Haptics.tap()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(filters.valuePicks ? Color.white : Theme.accent2)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Value picks")
                            .font(Theme.text(13, weight: .heavy))
                        Text("Common avatar with a high-tier netlist · double rare · near floor with high NAND")
                            .font(Theme.text(9.5, weight: .medium))
                            .opacity(0.92)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 2)
                    Image(systemName: filters.valuePicks ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundStyle(filters.valuePicks ? Color.white : Theme.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(pickBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(Theme.accent.opacity(filters.valuePicks ? 0 : 0.45), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            HStack(spacing: 6) {
                FilterChip(title: String(localized: "Listed only"), isOn: filters.listedOnly) {
                    filters.listedOnly.toggle()
                    Haptics.select()
                }
                FilterChip(title: String(localized: "High NAND"), isOn: filters.highNAND, tint: Theme.up) {
                    filters.highNAND.toggle()
                    Haptics.select()
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var pickBackground: LinearGradient {
        if filters.valuePicks {
            return LinearGradient(colors: [Theme.accent, Theme.accent2],
                                  startPoint: .leading,
                                  endPoint: .trailing)
        }
        return LinearGradient(colors: [Theme.accent.opacity(0.14), Theme.accent.opacity(0.05)],
                              startPoint: .leading,
                              endPoint: .trailing)
    }

    // MARK: - Search & sort

    private var searchRow: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.dim)
                TextField("Search token number", text: $filters.query)
                    .font(Theme.mono(12.5, weight: .semibold))
                    .keyboardType(.numberPad)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(Theme.ink)
                if !filters.query.isEmpty {
                    Button {
                        filters.query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.dim)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(Theme.line, lineWidth: 1))

            Menu {
                ForEach(GallerySort.allCases) { option in
                    Button {
                        filters.sort = option
                        Haptics.select()
                    } label: {
                        if filters.sort == option {
                            Label(option.label, systemImage: "checkmark")
                        } else {
                            Text(option.label)
                        }
                    }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.ink2)
                    .frame(width: 38, height: 34)
                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.card))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(Theme.line, lineWidth: 1))
            }
            .accessibilityLabel(String(localized: "Sort"))
        }
    }

    // MARK: - Grid

    private var countLine: some View {
        HStack(spacing: 6) {
            Text(String(format: String(localized: "%lld shown of %lld"), min(visible, rows.count), rows.count))
                .font(Theme.text(10.5, weight: .semibold))
                .foregroundStyle(Theme.muted)
            if filters.valuePicks {
                Text(String(format: String(localized: "%lld picks"), rows.count))
                    .font(Theme.text(10.5, weight: .bold))
                    .foregroundStyle(Theme.accent2)
            }
            Spacer(minLength: 0)
            if let snapshot = market.snapshot {
                Text(Fmt.clock(snapshot.fetchedAt))
                    .font(Theme.mono(10, weight: .semibold))
                    .foregroundStyle(Theme.dim)
            } else if market.isLoading {
                Text("Loading…")
                    .font(Theme.text(10.5))
                    .foregroundStyle(Theme.dim)
            }
        }
    }

    private var grid: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(rows.prefix(visible)) { row in
                Button {
                    detail = row.token
                    Haptics.tap()
                } label: {
                    TokenCard(row: row, showPick: filters.valuePicks)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var loadMore: some View {
        Button {
            visible += 90
            Haptics.tap()
        } label: {
            Text("Load 90 more")
                .font(Theme.text(12.5, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let error = market.lastError {
                Text(error)
                    .font(Theme.text(10.5))
                    .foregroundStyle(Theme.down)
            }
            if rows.isEmpty, !market.isLoading {
                EmptyNote(symbol: "rectangle.on.rectangle.slash",
                          title: String(localized: "Nothing matches these filters"),
                          message: String(localized: "Turn off “Listed only” or clear the rarity chips to see the whole atlas."))
            }
            Text("Read-only atlas · no wallet, no orders, no purchases. Prices come from the public OKX Web3 market feed and ownership from the X Layer chain.")
                .font(Theme.text(9.5))
                .foregroundStyle(Theme.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Actions

    private func rebuild() {
        rows = GalleryEngine.rows(filters: filters, market: market.snapshot)
        if visible < 90 { visible = 90 }
    }
}
