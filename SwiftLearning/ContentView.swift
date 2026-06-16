import SwiftUI

struct ContentView: View {
    @State private var user: User?
    @State private var isLoading = false
    @State private var errorMessage: String?
    let worker: WorkModule
    @State private var fetchTask: Task<Void, Never>?
    
    var body: some View {
        UserListView()
    }
    
    
    
    func fetchUser() async {
        isLoading = true
        errorMessage = nil

        do {
            guard let url = URL(string: "https://jsonplaceholder.typicode.com/users/1") else {
                throw NetworkError.invalidData
            }
            let user = try await worker.fetch(url, as: UserDTO.self)
            
            self.user = User(id: UUID(), name: user.name, email: user.email, phone: user.phone)
            self.user?.address = "\(user.address.city, default: "No Address")"
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
    
}

struct UserListView: View {
    @StateObject var viewModel = UserListViewModel()

    var body: some View {
        content
            .navigationTitle("User List")
            .task {
                do {
                    try await viewModel.fetchData()
                } catch  {
                    print("error viewModel fetchData")
                }
            }
    }
    
    @ViewBuilder
    var content: some View {
        if viewModel.isLoading {
            ProgressView()
        } else {
            List(viewModel.users ?? []) { user in
                VStack(alignment: .leading, spacing: 6) {
                    Text(user.name ?? "Unknown Name")
                        .font(.headline)
                    Text(user.email ?? "Unknown Email")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 4)
            }
        }
    }
}

