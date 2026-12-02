import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import AccountContext
import PresentationDataUtils
import ContextUI
import AyuSettings

/// The account's blocked users and channels, for "hide messages from blocked".
/// Kept in memory; refreshed when a chat opens. Bots are left out: stopping a
/// bot blocks it, and its messages in groups must not vanish.
/// Everything but `peerIds` runs on the main queue.
final class AyuBlockedPeers {
    static let shared = AyuBlockedPeers()
    /// Posted on the main queue when the list changes.
    static let didChangeNotification = Notification.Name("WndrGramBlockedPeersDidChange")

    private let values = Atomic<[EnginePeer.Id: Set<EnginePeer.Id>]>(value: [:])
    private var contexts: [EnginePeer.Id: (context: BlockedPeersContext, disposable: Disposable, timestamp: Double)] = [:]

    func peerIds(accountPeerId: EnginePeer.Id) -> Set<EnginePeer.Id> {
        return self.values.with { $0[accountPeerId] ?? Set() }
    }

    func refresh(account: Account) {
        let accountPeerId = account.peerId
        let timestamp = CFAbsoluteTimeGetCurrent()
        if let current = self.contexts[accountPeerId] {
            if timestamp - current.timestamp < 60.0 {
                return
            }
            current.disposable.dispose()
        }
        let context = BlockedPeersContext(account: account, subject: .blocked)
        let disposable = (context.state
        |> deliverOnMainQueue).start(next: { [weak self, weak context] state in
            guard let self, let context, !state.isLoadingMore else {
                return
            }
            if state.canLoadMore {
                context.loadMore()
                return
            }
            var peerIds = Set<EnginePeer.Id>()
            for peer in state.peers {
                if let user = peer.peer as? TelegramUser, user.botInfo != nil {
                    continue
                }
                peerIds.insert(peer.peerId)
            }
            let previous = self.values.swap(self.values.with { values in
                var values = values
                values[accountPeerId] = peerIds
                return values
            })
            if previous[accountPeerId] != peerIds {
                NotificationCenter.default.post(name: AyuBlockedPeers.didChangeNotification, object: nil)
            }
        })
        self.contexts[accountPeerId] = (context, disposable, timestamp)
    }
}

/// Which messages of a chat are hidden on this device: people hidden locally,
/// blocked people and the regular-expression filter.
struct AyuMessageFilter: Equatable {
    private let hiddenPeerIds: Set<Int64>
    private let blockedPeerIds: Set<EnginePeer.Id>
    private let pattern: String
    private let filterPrivateChats: Bool

    /// Nil when nothing can be hidden.
    static func current(accountPeerId: EnginePeer.Id) -> AyuMessageFilter? {
        let settings = AyuSettings.current
        let filter = AyuMessageFilter(
            hiddenPeerIds: Set(settings.hiddenPeerIds),
            blockedPeerIds: settings.hideBlockedMessages ? AyuBlockedPeers.shared.peerIds(accountPeerId: accountPeerId) : Set(),
            pattern: settings.messageFilterPattern,
            filterPrivateChats: settings.messageFilterInPrivateChats
        )
        if filter.hiddenPeerIds.isEmpty && filter.blockedPeerIds.isEmpty && filter.pattern.isEmpty {
            return nil
        }
        return filter
    }

    private static let expressions = Atomic<[String: NSRegularExpression]>(value: [:])

    private static func expression(_ pattern: String) -> NSRegularExpression? {
        if pattern.isEmpty {
            return nil
        }
        if let cached = self.expressions.with({ $0[pattern] }) {
            return cached
        }
        guard let expression = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        // One pattern is in use at a time; older ones are dropped.
        let _ = self.expressions.swap([pattern: expression])
        return expression
    }

    /// Groups, channels and their comments; private chats are only filtered by
    /// the expression, when the user asked for it.
    static func isSharedChat(_ peerId: EnginePeer.Id) -> Bool {
        return peerId.namespace == Namespaces.Peer.CloudGroup || peerId.namespace == Namespaces.Peer.CloudChannel
    }

    func hides(_ message: EngineRawMessage, accountPeerId: EnginePeer.Id) -> Bool {
        if !message.effectivelyIncoming(accountPeerId) || message.id.peerId == accountPeerId {
            return false
        }
        let chatPeerId = message.id.peerId
        let isSharedChat = AyuMessageFilter.isSharedChat(chatPeerId)
        if isSharedChat {
            if let author = message.author, author.id != chatPeerId {
                if self.hiddenPeerIds.contains(author.id.toInt64()) || self.blockedPeerIds.contains(author.id) {
                    return true
                }
            }
            if let forwardAuthor = message.forwardInfo?.author, forwardAuthor.id != chatPeerId, self.hiddenPeerIds.contains(forwardAuthor.id.toInt64()) {
                return true
            }
        }
        if isSharedChat || self.filterPrivateChats, !message.text.isEmpty, let expression = AyuMessageFilter.expression(self.pattern) {
            let text = message.text
            if expression.firstMatch(in: text, options: [], range: NSRange(location: 0, length: (text as NSString).length)) != nil {
                return true
            }
        }
        return false
    }
}

/// Up to a thousand of the author's newest messages in the chat.
func ayuAuthorMessageIds(context: AccountContext, peerId: EnginePeer.Id, threadId: Int64?, authorId: EnginePeer.Id) -> Signal<[EngineMessage.Id], NoError> {
    func load(state: SearchMessagesState?, page: Int) -> Signal<[EngineMessage.Id], NoError> {
        return context.engine.messages.searchMessages(location: .peer(peerId: peerId, fromId: authorId, tags: nil, reactions: nil, threadId: threadId, minDate: nil, maxDate: nil), query: "", state: state)
        |> mapToSignal { result, updatedState -> Signal<[EngineMessage.Id], NoError> in
            if result.completed || page >= 9 {
                return .single(result.messages.filter { message in
                    if message.id.peerId != peerId || message.author?.id != authorId {
                        return false
                    }
                    return !message.media.contains(where: { $0 is TelegramMediaAction })
                }.map { $0.id })
            }
            return load(state: updatedState, page: page + 1)
        }
    }
    return load(state: nil, page: 0)
}

extension ChatControllerImpl {
    /// Whether adding `reaction` has to be confirmed first: the chat has not been joined.
    func ayuReactionNeedsConfirmation(_ reaction: MessageReaction.Reaction) -> Bool {
        guard AyuSettings.current.confirmReactionsInUnjoinedChats else {
            return false
        }
        if case .stars = reaction {
            return false
        }
        guard let channel = self.presentationInterfaceState.renderedPeer?.peer as? TelegramChannel else {
            return false
        }
        return channel.participationStatus != .member
    }

    func ayuPresentReactionConfirmation(apply: @escaping () -> Void) {
        let strings = self.presentationData.strings
        self.present(textAlertController(context: self.context, title: "Поставить реакцию?", text: "Вы не вступили в этот чат. Реакция будет видна другим.", actions: [
            TextAlertAction(type: .genericAction, title: strings.Common_No, action: {}),
            TextAlertAction(type: .defaultAction, title: strings.Common_Yes, action: apply)
        ]), in: .window(.root))
    }

    /// "To the start of the chat" for the menu of the chat's avatar.
    func ayuJumpToStartContextMenuItem() -> ContextMenuItem? {
        guard AyuSettings.current.jumpToStartInChatMenu else {
            return nil
        }
        return .action(ContextMenuActionItem(text: "В начало чата", icon: { theme in
            return generateTintedImage(image: UIImage(systemName: "arrow.up.to.line"), color: theme.actionSheet.primaryTextColor)
        }, action: { [weak self] _, f in
            f(.dismissWithoutContent)
            self?.scrollToStartOfHistory()
        }))
    }
}
