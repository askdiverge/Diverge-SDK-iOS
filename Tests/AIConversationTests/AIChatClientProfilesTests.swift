//
//  AIChatClientProfilesTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversation
import AIConversationEngine

@Suite("AIChat — client profiles")
struct AIChatClientProfilesTests {

    @Test("the build requests product recommendation and customer service")
    func requestsProductRecommendationAndCustomerService() {
        #expect(AIChat.requestedClientProfiles == [.productRecommendation, .customerService])
        #expect(
            ClientProfile.headerValue(for: AIChat.requestedClientProfiles)
                == "product-recommendation, customer-service"
        )
    }
}
