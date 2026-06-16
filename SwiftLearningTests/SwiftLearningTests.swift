//
//  SwiftLearningTests.swift
//  SwiftLearningTests
//
//  Created by Minh Nguyen's Mac on 3/28/26.
//

import XCTest
@testable import SwiftLearning
import Testing

final class SwiftLearningTests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    func testExample() throws {
        // This is an example of a functional test case.
        // Use XCTAssert and related functions to verify your tests produce the correct results.
        // Any test you write for XCTest can be annotated as throws and async.
        // Mark your test throws to produce an unexpected failure when your test encounters an uncaught error.
        // Mark your test async to allow awaiting for asynchronous code to complete. Check the results with assertions afterwards.
    }

    func testPerformanceExample() throws {
        // This is an example of a performance test case.
        self.measure {
            // Put the code you want to measure the time of here.
        }
    }
}

@Suite
struct ModuleTests {
    private let service = ProductService()
    init() {
        
    }
    
    @Test
    func testFetch() async throws {
        let products = try await service.fetchProducts()
        #expect(products.count>0)
    }
    
    
    @Test("Group by cate", arguments: [("Phone"),("Tablet")])
    func testFilterByCategory(cate: String) async throws {
        let products = try await service.filterByCategory(cate)
        #expect(products.count>0)
    }
    
    @Test
    func testGroupByCategrory() async throws {
        let group = try await service.groupByCate()
        let cateKeys = ["Phone","Tablet","Computer"]
        let cateValues = cateKeys.compactMap {
            group[$0]
        }
        #expect(cateValues.count == cateKeys.count)
    }
    
    @Test
    func testTest() async throws {
        let result = try await testStreamNotification()
        let expect = [1,2,3]
        #expect(result == expect)
    }
}

