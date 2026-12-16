import SwiftUI

/// Only mounted when the app cannot safely select a home on its own.
struct HomeRecovery: View {
    @ObservedObject var model: AquariumStore
    @State private var confirmStarter = false
    @State private var failed = false

    var body: some View {
        ScrollView {
            VStack(spacing:18) {
                Image(systemName:"water.waves").font(.largeTitle)
                Text(model.choices.isEmpty ? "Your aquarium is unavailable" : "Choose your aquarium")
                    .font(.title.bold())
                if model.damaged {
                    Text("A local save couldn’t be opened. We’ll keep the original file if you continue.")
                } else if model.choices.isEmpty {
                    Text("Check that your device is unlocked, then try again. Your save hasn’t changed.")
                } else {
                    Text("We found two different homes on this device. Pick one to continue. Both originals will be kept.")
                }
                ForEach(model.choices) { choice in
                    VStack(spacing:8) {
                        WidgetScene(tank:choice.tank,compact:false,index:1,showEvent:false)
                            .aspectRatio(338.0/158,contentMode:.fit)
                            .clipShape(.rect(cornerRadius:24))
                        Text(choice.tank.residents[0].name).font(.headline)
                        Text(choice.date.formatted(date:.long,time:.standard))
                        Text("Rooms \(choice.tank.plan.rooms.count) · Objects \(choice.tank.placed.count)")
                            .font(.subheadline)
                        Button("Use this aquarium") { choose(choice) }
                            .buttonStyle(.borderedProminent)
                    }
                }
                if model.choices.isEmpty {
                    Button("Try again") { model.openHome() }.buttonStyle(.borderedProminent)
                    if model.damaged {
                        Button("Start with a new aquarium") { confirmStarter = true }
                    }
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth:400).padding()
            .frame(maxWidth:.infinity)
        }
        .confirmationDialog("Keep the damaged file and start a new aquarium?",isPresented:$confirmStarter,
                            titleVisibility:.visible) {
            Button("Keep file and start fresh") { choose(nil) }
            Button("Cancel",role:.cancel) {}
        } message: {
            Text("After opening the new home you can sign in to restore an available cloud backup.")
        }
        .alert("Couldn’t save your selection",isPresented:$failed) {
            Button("Retry") { model.openHome() }
        } message: {
            Text("Check your available storage, then try again.")
        }
    }

    private func choose(_ choice: HomeFiles.Choice?) {
        do { try model.chooseHome(choice) }
        catch { failed = true }
    }
}
