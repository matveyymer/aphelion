import SwiftUI

struct FirstLaunchView: View {
    let onFinish:(String?,FirstLaunchPreferences?)->Void
    @State private var name=""
    @State private var selectedName:String?
    @State private var preferences=FirstLaunchPreferences.load()
    @State private var configuring=false

    private var validName:String? {LocalProfile.normalizedName(name)}

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment:.leading,spacing:10) {
                        Image(systemName:"globe.americas.fill")
                            .font(.largeTitle)
                            .foregroundStyle(.cyan)
                            .accessibilityHidden(true)
                        Text("Aphelion").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                        Text("setup.welcome.detail").foregroundStyle(.secondary)
                    }
                    .padding(.vertical,12)
                }
                Section {
                    TextField("profile.nickname",text:$name)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.continue)
                        .onChange(of:name) { _,value in
                            let trimmed=LocalProfile.editedName(value)
                            if value != trimmed {name=trimmed}
                        }
                        .onSubmit {
                            if let validName {advance(with:validName)}
                        }
                } header: {
                    Text("profile.title")
                } footer: {
                    Text("profile.onDevice")
                }
                Section {
                    Button("setup.continue") { if let validName {advance(with:validName)} }
                        .disabled(validName == nil)
                    Button("setup.noProfile") { advance(with:nil) }
                    Button("setup.skipAll") { onFinish(nil,nil) }
                }
            }
            .navigationTitle("setup.welcome")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented:$configuring) {
                Form {
                    Section {
                        Picker("Язык",selection:$preferences.language) {
                            Text("Русский").tag(FirstLaunchPreferences.Language.ru)
                            Text("English").tag(FirstLaunchPreferences.Language.en)
                        }
                        Picker("Частота кадров",selection:$preferences.frameRate) {
                            Text("30 FPS").tag(FirstLaunchPreferences.FrameRate.standard)
                            Text("60 FPS").tag(FirstLaunchPreferences.FrameRate.high)
                        }
                        Toggle("haptics.toggle",isOn:$preferences.haptics)
                        Button {
                            NativeHaptics.preview(isEnabled:preferences.haptics)
                        } label: {
                            Label("haptics.test",systemImage:"waveform.path")
                        }
                        .disabled(!preferences.haptics)
                    } footer: {
                        Text("setup.changeLater")
                    }
                    Section {
                        Button("setup.openMap") { onFinish(selectedName,preferences) }
                        Button("setup.keepPreferences") { onFinish(selectedName,nil) }
                    }
                }
                .navigationTitle("setup.preferences")
                .navigationBarTitleDisplayMode(.inline)
            }
        }
        .environment(\.locale,Locale(identifier:preferences.language.rawValue))
    }

    private func advance(with name:String?) {
        selectedName=name
        configuring=true
    }
}

struct LocalProfileSettings: View {
    @AppStorage(LocalProfile.nameKey) private var savedName=""
    @State private var draft=""
    @State private var confirmingRemoval=false

    private var newName:String? {LocalProfile.normalizedName(draft)}

    var body: some View {
        Form {
            Section {
                if savedName.isEmpty {
                    Text("profile.none").foregroundStyle(.secondary)
                }
                TextField("profile.nickname",text:$draft)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onChange(of:draft) { _,name in
                        let bounded=LocalProfile.editedName(name)
                        if name != bounded {draft=bounded}
                    }
                    .onSubmit(save)
            } footer: {
                Text("profile.onDevice")
            }.aphelionWallpaperRows()
            Section {
                Button("profile.save",action:save)
                    .disabled(newName == nil || newName == savedName)
                if !savedName.isEmpty {
                    Button("profile.remove",role:.destructive) {confirmingRemoval=true}
                }
            }.aphelionWallpaperRows()
        }
        .aphelionWallpaper()
        .onAppear {draft=savedName}
        .navigationTitle("profile.title")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("profile.removeQuestion",isPresented:$confirmingRemoval,titleVisibility:.visible) {
            Button("profile.remove",role:.destructive) {
                LocalProfile.setName(nil)
                savedName=""
                draft=""
            }
        }
    }

    private func save() {
        guard let newName else {return}
        savedName=newName
        draft=newName
    }
}
