import SwiftUI

struct MultiplayerPanel: View {
    @ObservedObject var home: AquariumStore
    @ObservedObject var cloud: CloudSync
    let close: () -> Void
    @State private var email = ""
    @State private var password = ""
    @State private var friendCode = ""
    @State private var restorePrevious: Bool?
    @State private var removeFriend: UUID?

    var body: some View {
        NavigationStack {
            List {
                if let message = cloud.message {
                    Text(message).font(.callout).foregroundStyle(.secondary)
                }
                if !cloud.configured {
                    Section("Saved on this iPhone") {
                        Label("Cloud setup pending",systemImage:"icloud.slash")
                        Text("This build isn’t connected to Supabase. Keep this app installed to keep your aquarium.")
                            .font(.callout)
                    }
                } else if cloud.vaultUnavailable {
                    Text("Backups are paused. You can still play at home.")
                } else if cloud.signedIn {
                    backups
                    if !cloud.needsRestore { friends }
                } else {
                    signIn
                }
                #if DEBUG
                Section("Local playtest") {
                    Button("Visit a sample aquarium",systemImage:"fish") { preview() }
                        .accessibilityIdentifier("sampleVisit")
                    Text("This room is on your phone. Pip remembers furniture he uses here.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                #endif
            }
            .disabled(cloud.busy)
            .navigationTitle("Friends & backups")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.topBarLeading) {
                    Button("Home") {
                        cloud.visit = nil
                        close()
                    }
                    .disabled(cloud.busy)
                    .accessibilityIdentifier("closeFriends")
                }
                if cloud.busy { ToolbarItem(placement:.topBarTrailing) { ProgressView() } }
            }
            .confirmationDialog("Restore this aquarium?",isPresented:Binding(
                get:{ restorePrevious != nil },set:{ if !$0 { restorePrevious = nil } }
            ),titleVisibility:.visible,presenting:restorePrevious) { previous in
                Button("Restore backup",role:.destructive) { Task { await cloud.restore(home,previous:previous) } }
            } message: { _ in
                Text("Your current aquarium will be archived on this device and replaced by the selected backup.")
            }
            .confirmationDialog("End this friendship?",isPresented:Binding(
                get:{ removeFriend != nil },set:{ if !$0 { removeFriend = nil } }
            ),titleVisibility:.visible,presenting:removeFriend) { id in
                Button("Remove friend",role:.destructive) { Task { await cloud.remove(id) } }
            }
        }
        .task(id:cloud.signedIn && !cloud.needsRestore) {
            guard cloud.signedIn, !cloud.needsRestore else { return }
            while cloud.busy {
                do { try await Task.sleep(for:.milliseconds(150)) } catch { return }
            }
            if !cloud.needsRestore && cloud.signedIn { await cloud.refreshFriends() }
        }
        .fullScreenCover(item:$cloud.visit) { visit in
            FriendVisit(tank:visit.tank,onEnjoy:home.learnVisiting) {
                cloud.visit = nil
                close()
            }
        }
        .fontDesign(.rounded)
    }

    private var signIn: some View {
        Section {
            TextField("Email address",text:$email)
                .keyboardType(.emailAddress).textContentType(.emailAddress)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .onAppear { if let linked = cloud.email { email = linked } }
            SecureField("Pilot password",text:$password).textContentType(.password)
            Button("Activate this iPhone") {
                Task {
                    await cloud.signIn(email:email.trimmingCharacters(in:.whitespacesAndNewlines),
                                       password:password,home:home)
                    password = ""
                }
            }.disabled(!email.contains("@") || password.isEmpty)
        } header: { Text("Automatic backups") } footer: {
            Text("Use your Aquarium pilot account. Signing in moves your account to this iPhone. Changes still on another phone won’t transfer. We’ll check for an existing backup before uploading.")
        }
    }

    private var backups: some View {
        Section("Automatic backups") {
            if let email = cloud.email { Text(email).font(.subheadline) }
            if cloud.needsRestore {
                Label("A backup is waiting",systemImage:"icloud.and.arrow.down")
                Text("Uploads are paused so this phone can’t replace your saved aquarium.").font(.callout)
            } else {
                Label(cloud.pending(home) ? "Waiting to back up" : "Backed up",systemImage:"icloud")
            }
            if let date = cloud.lastBackup {
                LabeledContent("Last backup",value:date.formatted(date:.abbreviated,time:.shortened))
            }
            Button("Check now") { Task { await cloud.sync(home) } }
            if cloud.revision > 0 { Button("Restore latest backup") { restorePrevious = false } }
            if cloud.revision > 1 { Button("Restore previous backup") { restorePrevious = true } }
        }
    }

    @ViewBuilder private var friends: some View {
        Section("Invite a friend") {
            if let invite = cloud.invite {
                Text(invite).font(.title2.monospaced()).textSelection(.enabled)
                Text("Share this code once. It expires in 15 minutes.").font(.footnote)
            }
            Button("Make a new invitation") { Task { await cloud.makeInvite() } }
            TextField("Friend’s invitation code",text:$friendCode)
                .autocorrectionDisabled().textInputAutocapitalization(.characters)
            Button("Accept invitation") {
                Task { await cloud.accept(friendCode); friendCode = "" }
            }.disabled(friendCode.isEmpty)
        }
        Section {
            ForEach(cloud.friends,id:\.self) { id in
                Button("Visit \(id.uuidString.prefix(8))",systemImage:"water.waves") {
                    Task { await cloud.enter(id,visitor:home.tank.residents[0]) }
                }.swipeActions {
                    Button("Remove",role:.destructive) { removeFriend = id }
                }
            }
            Button("Refresh friends") { Task { await cloud.refreshFriends() } }
        } header: { Text("Friends") } footer: {
            Text("Visit a friend’s saved room as your own Pip. Friends can use furniture and learn new favorites. Everything stays in its owner’s aquarium.")
        }
    }

    #if DEBUG
    private func preview() {
        var sample = Tank()
        sample.place(.seaweed,at:TankPoint(0,0.22))
        sample.place(.rock,at:TankPoint(-0.4,0.91))
        sample.place(.fountain,at:TankPoint(0.46,0.84))
        sample.positions[.tv] = TankPoint(-0.25,0.56)
        sample.positions[.armchair] = TankPoint(0.23,0.54)
        sample.positions[.stool] = TankPoint(0.08,0.69)
        sample.place(.table,at:TankPoint(0,1.14))
        _ = sample.attach(.lamp,to:.table,slot:0)
        guard let data = try? VisitLayout(sample).encoded(),
              let room = try? VisitLayout.open(data,checksum:data.cloudHash,visitor:home.tank.residents[0]) else { return }
        cloud.visit = .init(tank:room)
    }
    #endif
}
