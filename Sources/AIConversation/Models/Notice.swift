//
//  Notice.swift
//  AIConversation
//
//  Created by Daniel Wennberg on 2026-06-26.
//

/// A transient notice: its edge, message, and auto-dismiss policy.
struct Notice: Equatable {

    enum Edge {
        case top
        case bottom
    }

    /// What the notice tells the visitor, which sets its icon and colours.
    enum Kind {
        /// Something didn't work, or can't happen now.
        case problem
        /// What the visitor asked for is done.
        case confirmation
    }

    let edge: Edge
    let message: String

    /// Delay after which it should auto-dismiss; `nil` to persist until cleared.
    let autoDismiss: Duration?

    var kind: Kind = .problem
}
