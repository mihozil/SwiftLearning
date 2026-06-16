//
//  File.swift
//  SwiftLearning
//
//  Created by Minh Nguyen's Mac on 3/28/26.
//

import Foundation
import SwiftUI
import UIKit

class WorkModule {
    
    func startWork() {
        Task {
            try await test()
        }
    }
    
    func fetch<T: Codable>(_ url: URL, as type:T.Type) async throws -> T {
        let (data, response) = try await URLSession.shared.data(from: url)
        if let response = response as? HTTPURLResponse,
           response.statusCode != 200 {
            throw NetworkError.serverError(response.statusCode)
        }
        
        let result = try JSONDecoder().decode(type, from: data)
        return result
    }
}


actor SafeCounter {
    var count: Int = 0
    func increase() {
        count+=1
    }
    func decrease() {
        count-=1
    }
    func reset() {
        count = 0
    }
}

class UnsafeCounter: @unchecked Sendable {
    var count: Int = 0
    func increase() {
        count+=1
    }
    func decrease() {
        count-=1
    }
    func reset() {
        count = 0
    }
}

actor ImageCache {
    private var cache: [String: Data] = [:]
    private var cacheTS: [String:Date] = [:]
    func store(key:String?, data: Data?) {
        guard let key = key, let data = data else {
            return
        }
        cache[key] = data
        cacheTS[key] = NSDate.now
    }
    func get(key: String?) -> Data? {
        guard let key = key else {
            return nil
        }
        return cache[key]
    }
    func getAll() -> [String:Data] {
        return cache
    }
    func clearExpired(olderThan date:Date) {
        for key in cacheTS.keys {
            let cacheDate = cacheTS[key]
            if cacheDate?.compare(date) == .orderedAscending {
                cacheTS.removeValue(forKey: key)
                cache.removeValue(forKey: key)
            }
        }
    }
    nonisolated var description: String {
        return "This is an ImageCache"
    }
}

func preloadImages(_ urls:[String]) async throws -> [String:Data] {
    let cache = ImageCache()
    return try await withThrowingTaskGroup(of: Data.self, body: { group in
        for url in urls {
            group.addTask(operation: {
                guard let data = try await mockDownload(url) else {
                    throw NSError.init(domain: "test", code: -1)
                }
                await cache.store(key: url, data: data)
                return data
            })
        }
        try await group.waitForAll()
        
        return await cache.getAll()
    })
}

func test() async throws {
    let urls: [String] = ["firstUrl","secondUrl","ThidUrl"]
    let datas = try await preloadImages(urls)
    print("result: ",datas.mapValues{value in
        String(data: value, encoding: .utf8)
    })
}

private func mockDownload(_ url: String) async throws -> Data? {
    try await Task.sleep(for:.seconds(0.5))
    let random = UUID().uuidString
    return random.data(using: .utf8)
}

actor UserService {
    private(set) var users : [User]?
    func fetchUsers() async throws -> [User] {
        if let users = self.users {
            return users
        }
        
        try await Task.sleep(for: .seconds(0.2))
        let users : [User] = [1...10].map {
            User(id: UUID(), name: "Minh_\($0)", email: "minhnht_\($0)", phone: "499\($0)")
        }
        cacheUser(users)
        return users
    }
    
    private func cacheUser(_ users:[User]) {
        self.users = users
    }
}

@MainActor
class UserListViewModel : ObservableObject {
    @Published var users: [User]?
    @Published var isLoading : Bool = false
    private let service = UserService()
    func fetchData() async throws {
        do {
            isLoading = true
            
            users = try await service.fetchUsers()
            isLoading = false
        } catch {
            print("fetchData failed: ",error)
        }
    }
    
}


struct Address: Codable {
    var city:String?
}

struct Profile {
    var name:String?
    var email:String?
    var age:Int?
    var address:Address?
}

func formatDisplay(profile: Profile?) -> String {
//    Viết hàm formatDisplay(_ profile: UserProfile?) -> String trả về string dạng "Nguyen Van A, 25, HCMC" — dùng optional chaining và ?? để fallback về "Unknown" cho từng field thiếu. Không dùng ! ở bất kỳ đâu.
    let name = profile?.name ?? "Unknown"
    let age = profile?.age.map{("\($0)")} ?? "Unknown"
    let city = profile?.address?.city ?? "Unknown"
    return "\(name), \(age), \(city)"
}

struct User : Identifiable, Codable {
    var id : UUID?
    
    var name: String?
    var email: String?
    var phone: String?
    var address: String?
}

protocol Repository {
    associatedtype Item: Identifiable, Codable
    func fetch() -> [Item]
    func findById(_ id:Item.ID) -> Item?
    mutating func save(_ item:Item)
    mutating func delete(_ id:Item.ID)
}

extension Repository {
    func export() -> Data? {
        let data = try? JSONEncoder().encode(self.fetch())
        return data
    }
}

protocol Transfromer {
    associatedtype Input
    associatedtype Output
    func transform(_ input:Input) -> Output
}

struct StringToInt: Transfromer {
    func transform(_ input: String) -> Int {
        return Int(input) ?? 0
    }
}

struct PriceFormatter: Transfromer {
    func transform(_ input: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0

        return (formatter.string(from: NSNumber(value: input)) ?? "") + "đ"
    }
}

struct UserDTO: Codable {
    let id: Int
    let name: String
    let email: String
    
    var address: Address
    var phone: String?
}

struct StringToDouble: Transfromer {
    func transform(_ input: String) -> Double {
        return Double(input) ?? 0
    }
}

func pipeline<A: Transfromer, B:Transfromer>(_ first: A,_ second: B) -> (A.Input) -> B.Output where A.Output == B.Input {
    return { input in
        let AOutput = first.transform(input)
        return second.transform(AOutput)
    }
}

enum NetworkError: Error {
    case timeout
    case noInternet
    case serverError(Int)
    case decodingFail
    case invalidData
}

struct NetworkResult<T: Codable> {
    let result: Result<T, NetworkError>
    
    static func success(_ value: T) -> NetworkResult<T> {
        NetworkResult(result: Result.success(value))
    }
    static func fail(_ error:NetworkError) -> NetworkResult<T> {
        NetworkResult(result: Result.failure(error))
    }
    
    func map<U: Codable>(_ transform:(T) -> U) -> NetworkResult<U> {
        switch result {
        case .success(let success):
            return .success(transform(success))
        case .failure(let failure):
            return .fail(failure)
        }
    }
    
    func flatMap<U: Codable>(_ transform:(T) -> NetworkResult<U>) -> NetworkResult<U> {
        switch result {
        case .success(let success):
            return transform(success)
        case .failure(let failure):
            return NetworkResult<U>.fail(failure)
        }
    }
    
    func recover(_ fallback: T) -> T {
        switch result {
        case .success(let success):
            return success
        case .failure:
            return fallback
        }
    }
}

func decode<T: Codable>(_ data:Data, as type:T.Type) -> NetworkResult<T> {
    guard let value = try? JSONDecoder().decode(type, from: data) else {
        return NetworkResult.fail(.decodingFail)
    }
    return NetworkResult.success(value)
}

enum AppError: Error {
    case validation(String)
    case network(Int)
    case parsing(String)
    case unauthorized
}

extension AppError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .validation(let error):
            return "ErrorValidation: \(error)"
        case .network(let error):
            return "Network: \(error)"
        case .parsing(let error):
            return "Parsing: \(error)"
        case .unauthorized:
            return "unauthorized"
        }
    }
}

func validateInput(_ input: String) throws(AppError) -> String {
    if input.count>3 {
        return input
    }
    throw AppError.validation("too short input")
}

func parseJSON(_ raw:String) throws(AppError) -> [String: Any] {
    guard let data = raw.data(using: .utf8) else {
        throw AppError.parsing("unable to parse raw")
    }
    
    do {
        let json = try JSONSerialization.jsonObject(with: data);
        guard let json = json as? [String: Any]
        else {
            throw AppError.parsing("unable to parse data")
        }
        return json
    } catch let error {
        throw AppError.parsing("unable to parse data: \(error.localizedDescription)")
    }
}

func processRequest(_ input: String) throws(AppError) -> [String: Any] {
    let input = try validateInput(input)
    let json = try parseJSON(input)
    return json
}

func fetchUser(id: Int,
               result: @escaping (Result<User,NetworkError>) -> Void) {
    let user = User(id: UUID(), name: "Minh", address: "HCM")
    result(Result.success(user))
}

func fetchUser2(id: Int,
               completion: @escaping (Result<User,NetworkError>) -> Void) {
    let result = Result.init(catching: {
        do {
            let user = try fetchUserError()
            completion(.success(user))
        } catch let error as NetworkError {
            completion(.failure(error))
        }
    })
}

func fetchUserError() throws(NetworkError) -> User {
    throw NetworkError.serverError(123)
}

func fetchUserSuccess() throws(NetworkError) -> User {
    let user = User(id: UUID(), name: "Minh", address: "HCM")
    return user
}

extension Result where Failure: Error {
    func on(success: (Success) -> Void, failure: (Failure) -> Void) {
        switch self {
        case .success(let value):
            success(value)
        case .failure(let error):
            failure(error)
        }
    }
}

struct RegistrationForm {
    let name: String
    let email: String
    let password: String
    let age: Int
}

enum RegistrationError : Error {
case invalidEmail(String)
case invalidPassword(String)
case invalidName(String)
case invalidAge(String)
case multiple([RegistrationError])
}

extension RegistrationError : LocalizedError {
    var errorDescription: String? {
        switch self {
        case .invalidEmail(let desc):
            return "InvalidEmail: \(desc)"
        case .invalidPassword(let desc):
            return "InvalidPassword: \(desc)"
        case .invalidName(let desc):
            return "InvalidName: \(desc)"
        case .invalidAge(let desc):
            return "InvalidAge: \(desc)"
        case .multiple(let errors):
            return "Invalid multiple: \(errors.compactMap{$0.errorDescription}.joined(separator: ","))"
        }
    }
}

func validateV2(_ form: RegistrationForm) throws(RegistrationError) -> RegistrationForm {
    var errors : [RegistrationError] = []
    if form.name.isEmpty {
        errors.append(.invalidName("Name must not be empty"))
    }
    if !form.email.contains("@") {
        errors.append(.invalidEmail("Email must contains @"))
    }
    if form.password.count<6 {
        errors.append(.invalidPassword("Password length must be at lest 6 characters"))
    }
    if form.age<13 {
        errors.append( .invalidAge("Age must be at least 13"))
    }
    guard errors.isEmpty else {
        throw .multiple(errors)
    }
    return form
}

func register(_ form: RegistrationForm) -> Result<User, RegistrationError> {
    do {
        let form = try validateV2(form)
        let user = User(id: UUID(), name: form.name, address: form.email)
        return Result.success(user)
    } catch {
        return Result.failure(error)
    }
}

extension Result where Success == User, Failure == RegistrationError {
    func log() {
        switch self {
        case .success(let value):
            print("Success: ",value)
        case .failure(let error):
            print("Failure: ",error.localizedDescription)
        }
    }
}

func fetchUserLegacy(id: Int) async throws -> User {
    let result = try await withCheckedThrowingContinuation{ continuation in
        DispatchQueue.global().async {
            Thread.sleep(forTimeInterval: 1)
            let user = User(id: UUID(), name: "Minh", address: "HCM")
            if (user.name == "Nguyen") {
                continuation.resume(returning: user)
            } else {
                continuation.resume(throwing: NetworkError.serverError(123))
            }
        }
    }
    return result
}

func loadUserLegacy(id: Int) {
    
    Task {
        do {
            let user = try await fetchUserLegacy(id: id)
            print("User: ",user)
        } catch {
            print("Error: ",error)
        }
    }
}

struct Post {
    let content: String
}

struct Notification {
    let content: String
    let count: Int
}

struct Dashboard {
    let user: User
    var post: Post?
    var noti: Notification?
    func fetchUser() async throws -> User {
        try await Task.sleep(for: .seconds(0.5))
        return user
    }
    func fetchPost() async throws -> Post {
        try await Task.sleep(for: . seconds(1.0))
        return Post(content: "This is post content")
    }
    func fetchNotification() async throws -> Notification {
        try await Task.sleep(for: .seconds(0.3))
        return Notification(content: "You have a new message", count: 1)
    }
}

func testSequence() async {
    
    let dashBoard = Dashboard(user: User(id: UUID(), name: "Minh", address: "HCM"))
    let clock = ContinuousClock()
    let start = clock.now
    
    do {
        let _ = try await dashBoard.fetchUser()
        let _ = try await dashBoard.fetchPost()
        let _ = try await dashBoard.fetchNotification()
        print("SequenceTime: ",clock.now-start)
    } catch {
        print(error)
    }
}

func testAsync() async {
    let dashBoard = Dashboard(user: User(id: UUID(), name: "Minh", address: "HCM"))
    let clock = ContinuousClock()
    let start = clock.now
    
    async let user = dashBoard.fetchUser()
    async let post = dashBoard.fetchPost()
    async let noti = dashBoard.fetchNotification()
    let _ = try? await (user, post, noti)
    print("AsyncTime: ",clock.now-start)
}

struct Product: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String?
    var price: Double = 0
    let category: String
    var inStock: Bool = false
}

protocol ProductRepositoryPrt {
    associatedtype Item: Identifiable
    mutating func addProduct(_ product: Item)
    func getProducts() -> [Item]
    func findById(_ id: Item.ID) -> Item?
    
}

struct InMemoryRepository : ProductRepositoryPrt {
    
    func findById(_ id: UUID) -> Product? {
        return productMap[id]
    }
    
    mutating func addProduct(_ product: Item) {
        products.append(product)
        productMap[product.id] = product
    }
    
    func getProducts() -> [Item] {
        return products
    }
    
    private var products: [Item] = []
    private var productMap : [Item.ID:Item] = [:]
    
}

actor ProductService {
    private var repo : InMemoryRepository = InMemoryRepository()

    func fetchProducts() async throws -> [Product] {
        let cachedProducts = repo.getProducts()
        if !cachedProducts.isEmpty {
            return cachedProducts
        }
        
        try await Task.sleep(for: .seconds(1))
        let products = [
            Product(id: UUID(), name: "iPhone", price: 25000000,
                    category: "Phone", inStock: true),
            Product(id: UUID(), name: "iPad", price: 18000000,
                    category: "Tablet", inStock: false),
            Product(id: UUID(), name: "Mac", price: 45000000,
                    category: "Computer", inStock: true),
        ]
        products.forEach{
            repo.addProduct($0)
        }
        return products
    }

    func filterByCategory(_ category: String) async throws -> [Product] {
        let products = try await self.fetchProducts()
        let result = products.filter {
            $0.category == category
        }
        return result
    }
    
    func groupByCate() async throws -> [String: [Product]] {
        let products = try await self.fetchProducts()
        return products.reduce(into: [:], { result, product in
            result[product.category, default: []].append(product)
        })
    }
}

@MainActor
class ProductViewController: UIViewController {
    var service = ProductService()
    var products: [Product] = []
    var filteredProducts: [Product] = []
    var groupCate : [String:[Product]] = [:]

    override func viewDidLoad() {
        super.viewDidLoad()
        Task {
            do {
                let products = try await service.fetchProducts()
                self.products = products
                self.filteredProducts = try await service.filterByCategory("Phone")
                self.groupCate = try await service.groupByCate()
            } catch  {
                print("fetchErrorProduct: ",error)
            }
        }
    }
}



