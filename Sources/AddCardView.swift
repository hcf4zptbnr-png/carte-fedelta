import SwiftUI

struct AddCardView: View {
    @EnvironmentObject private var store: CardStore
    @Environment(\.dismiss) private var dismiss

    var scannedNumber: String?
    var scannedKind: BarcodeKind?
    /// 编辑已有卡时传入
    var editingCard: LoyaltyCard?

    @State private var presetName = ItalianStores.presets[0].name
    @State private var customStoreName = ""
    @State private var customDomain = ""
    @State private var cardName = ""
    @State private var number = ""
    @State private var kind: BarcodeKind = .ean13
    @State private var note = ""
    @State private var showingScanner = false
    @State private var didPrefill = false

    private var isCustom: Bool { presetName == ItalianStores.customName }
    private var storeName: String {
        isCustom ? customStoreName.trimmingCharacters(in: .whitespaces)
                 : presetName
    }
    private var previewDomain: String {
        if isCustom { return LogoStore.sanitizeDomain(customDomain) }
        return ItalianStores.presets.first { $0.name == presetName }?.domain ?? ""
    }
    private var previewColorHex: String {
        ItalianStores.presets.first { $0.name == presetName }?.colorHex ?? "#1F6FEB"
    }
    private var canSave: Bool {
        !storeName.isEmpty && !number.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    BrandCardView(storeName: storeName.isEmpty ? "会员卡" : storeName,
                                  domain: previewDomain,
                                  colorHex: previewColorHex,
                                  note: note.trimmingCharacters(in: .whitespaces))
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                        .listRowBackground(Color.clear)
                }
                Section("商店") {
                    NavigationLink {
                        StorePickerView(selection: $presetName)
                    } label: {
                        HStack {
                            Text("选择公司")
                            Spacer()
                            Text(presetName)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    if isCustom {
                        TextField("公司名称", text: $customStoreName)
                        TextField("官网域名（可选，如 esselunga.it，用于下载 logo）", text: $customDomain)
                            .keyboardType(.URL)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                    }
                    TextField("卡名（可选，如 Fìdaty Card）", text: $cardName)
                }

                Section("卡号") {
                    HStack {
                        TextField("卡号 / 条码内容", text: $number)
                            .keyboardType(.numbersAndPunctuation)
                            .autocorrectionDisabled()
                        Button {
                            showingScanner = true
                        } label: {
                            Image(systemName: "barcode.viewfinder")
                                .font(.title3)
                        }
                    }
                    Picker("条码类型", selection: $kind) {
                        ForEach(BarcodeKind.allCases) { k in
                            Text(k.rawValue).tag(k)
                        }
                    }
                    if !number.isEmpty,
                       let image = BarcodeImage.make(number: number, kind: kind) {
                        Image(uiImage: image)
                            .resizable()
                            .interpolation(.none)
                            .scaledToFit()
                            .frame(maxHeight: kind == .qr ? 160 : 90)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                }

                Section("备注（显示在卡片上）") {
                    TextField("如 Hainan / Yinyin / 我的 / 老婆的", text: $note)
                    Text("同一家超市有多张卡时，备注会以小字标签显示在卡片上，方便区分用哪张。")
                        .font(.caption).foregroundStyle(.secondary)
                }

                Section {
                    Text("会员卡只保存在这台手机上，永不上传。联网仅用于下载和更新公司 logo 图片。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(editingCard == nil ? "添加会员卡" : "编辑会员卡")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(!canSave)
                }
            }
            .fullScreenCover(isPresented: $showingScanner) {
                ScannerView { value, scannedKind in
                    number = value
                    kind = scannedKind
                    showingScanner = false
                } onCancel: {
                    showingScanner = false
                }
                .ignoresSafeArea()
            }
            .onAppear(perform: prefill)
            .onChange(of: presetName) { _, newValue in
                if editingCard == nil,
                   let preset = ItalianStores.presets.first(where: { $0.name == newValue }) {
                    cardName = preset.cardName
                }
            }
        }
    }

    private func prefill() {
        guard !didPrefill else { return }
        didPrefill = true
        if let editingCard {
            if let preset = ItalianStores.preset(forStoreName: editingCard.storeName) {
                presetName = preset.name
            } else {
                presetName = ItalianStores.customName
                customStoreName = editingCard.storeName
                customDomain = editingCard.domain
            }
            cardName = editingCard.cardName
            number = editingCard.number
            kind = editingCard.kind
            note = editingCard.note
        } else {
            cardName = ItalianStores.presets[0].cardName
            if let scannedNumber {
                number = scannedNumber
            }
            if let scannedKind {
                kind = scannedKind
            }
        }
    }

    private func save() {
        let preset = ItalianStores.presets.first { $0.name == presetName }
        var card = editingCard ?? LoyaltyCard(storeName: storeName, number: number)
        card.storeName = storeName
        card.cardName = cardName.trimmingCharacters(in: .whitespaces)
        card.number = number.trimmingCharacters(in: .whitespaces)
        card.kind = kind
        card.note = note.trimmingCharacters(in: .whitespaces)
        card.domain = isCustom ? LogoStore.sanitizeDomain(customDomain)
                               : (preset?.domain ?? "")
        if let preset { card.colorHex = preset.colorHex }
        if editingCard == nil {
            store.add(card)
        } else {
            store.update(card)
        }
        // 添加/保存后立即下载该公司高清 logo 并缓存本地
        LogoStore.shared.ensureLogo(domain: card.resolvedDomain)
        dismiss()
    }
}


/// 公司选择页：全部公司单独一项，按字母 A-Z 分组排序，可搜索。
struct StorePickerView: View {
    @Binding var selection: String
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    private var filtered: [StorePreset] {
        guard !searchText.isEmpty else { return ItalianStores.presets }
        return ItalianStores.presets.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.domain.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var sections: [(letter: String, stores: [StorePreset])] {
        Dictionary(grouping: filtered) { preset in
            String(preset.name.prefix(1)).uppercased()
        }
        .map { (letter: $0.key, stores: $0.value) }
        .sorted { $0.letter < $1.letter }
    }

    var body: some View {
        List {
            ForEach(sections, id: \.letter) { section in
                Section(section.letter) {
                    ForEach(section.stores) { preset in
                        row(name: preset.name, colorHex: preset.colorHex,
                            domain: preset.domain,
                            selected: selection == preset.name) {
                            selection = preset.name
                            dismiss()
                        }
                    }
                }
            }
            Section {
                row(name: ItalianStores.customName, colorHex: "#1F6FEB",
                    domain: "",
                    selected: selection == ItalianStores.customName) {
                    selection = ItalianStores.customName
                    dismiss()
                }
            } footer: {
                Text("共 \(ItalianStores.presets.count) 家公司，每家单独一项。找不到就选「其他」，手动填公司名和官网域名。")
            }
        }
        .searchable(text: $searchText, prompt: "搜索公司")
        .navigationTitle("选择公司")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(name: String, colorHex: String, domain: String, selected: Bool,
                     action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                StoreLogoView(storeName: name, domain: domain, colorHex: colorHex,
                              width: 48, height: 34, cornerRadius: 8,
                              autoDownload: false)
                Text(name)
                    .foregroundStyle(.primary)
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(KTheme.purple)
                        .fontWeight(.semibold)
                }
            }
        }
    }
}
