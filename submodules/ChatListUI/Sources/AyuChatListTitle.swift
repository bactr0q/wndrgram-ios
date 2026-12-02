import Foundation
import SwiftSignalKit
import TelegramCore
import AccountContext
import ChatListTitleView
import LocalizedPeerData
import AyuSettings

/// WndrGram: what the settings change in the root chat list's header.
public struct AyuChatListHeaderState: Equatable {
    public let status: NetworkStatusTitle.Status?
    /// Replaces "Chats"; nil keeps it.
    public let title: String?
    public let hidesConnectionStatus: Bool
    public let neutralComposeButton: Bool
    public let showsSettingsButton: Bool

    public static let empty = AyuChatListHeaderState(status: nil, title: nil, hidesConnectionStatus: false, neutralComposeButton: false, showsSettingsButton: false)

    public init(status: NetworkStatusTitle.Status?, title: String?, hidesConnectionStatus: Bool, neutralComposeButton: Bool, showsSettingsButton: Bool) {
        self.status = status
        self.title = title
        self.hidesConnectionStatus = hidesConnectionStatus
        self.neutralComposeButton = neutralComposeButton
        self.showsSettingsButton = showsSettingsButton
    }
}

/// The root chat list's header state: the account's status, as stock, with the settings applied.
public func ayuChatListHeaderState(context: AccountContext) -> Signal<AyuChatListHeaderState, NoError> {
    return combineLatest(
        context.engine.data.subscribe(TelegramEngine.EngineData.Item.Peer.Peer(id: context.account.peerId)),
        AyuSettings.shared.signal
    )
    |> map { peer, settings -> AyuChatListHeaderState in
        var status: NetworkStatusTitle.Status?
        if !settings.hideHeaderEmojiStatus, case let .user(user) = peer {
            if let emojiStatus = user.emojiStatus {
                status = .emoji(emojiStatus)
            } else if user.isPremium {
                status = .premium
            }
        }
        var title: String?
        switch settings.chatListTitleMode {
        case 1:
            title = "WndrGram"
        case 2:
            if let addressName = peer?.addressName, !addressName.isEmpty {
                title = "@\(addressName)"
            }
        case 3:
            if let name = peer?.compactDisplayTitle, !name.isEmpty {
                title = name
            }
        default:
            break
        }
        return AyuChatListHeaderState(
            status: status,
            title: title,
            hidesConnectionStatus: settings.hideHeaderConnectionStatus,
            neutralComposeButton: settings.neutralComposeButton,
            showsSettingsButton: settings.hideTabBar
        )
    }
    |> distinctUntilChanged
}
