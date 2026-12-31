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
    @State private var cardName = ""
    @State private var number = ""
    @State private var kind: BarcodeKind = .ean13
    @State private var note = ""
    @State private var showingScanner = false
    @State private var didPrefill = false

    private var isCustom: Bool { presetName == "Altro / 其他" }
    private var storeName: String {
        isCustom ? customStoreName.trimmingCharacters(in: .whitespaces)
                 : presetName
    }
    private var canSave: Bool {
        !storeName.isEmpty && !number.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("商店") {
                    Picker("选择商店", selection: $presetName) {
                        ForEach(ItalianStores.presets) { preset in
                            Text(preset.name).tag(preset.name)
                        }
                    }
                    if isCustom {
                        TextField("商店名称", text: $customStoreName)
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
                    Text("卡号只保存在这台手机上，App 不联网、不上传。")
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
            if ItalianStores.presets.contains(where: { $0.name == editingCard.storeName }) {
                presetName = editingCard.storeName
            } else {
                presetName = "Altro / 其他"
                customStoreName = editingCard.storeName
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
        if editingCard == nil {
            card.colorHex = preset?.colorHex ?? "#1F6FEB"
            store.add(card)
        } else {
            store.update(card)
        }
        dismiss()
    }
}
