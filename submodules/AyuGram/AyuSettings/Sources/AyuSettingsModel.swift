import Foundation

public enum AyuSendWithoutSoundOption: Int32, Codable {
    case never = 0
    case always = 1
    case whenGhostModeIsOn = 2
}

public enum AyuPeerIdDisplay: Int32, Codable {
    case hidden = 0
    case botApi = 1
    case telegram = 2
}

/// Full settings payload. Adding a field here is safe: decoding uses
/// per-field defaults, so older settings files keep loading.
public struct AyuSettingsData: Codable, Equatable {
    // MARK: Ghost mode
    public var sendReadMessages: Bool = true
    public var sendReadStories: Bool = true
    public var sendOnlinePackets: Bool = true
    public var sendUploadProgress: Bool = true
    public var sendTypingStatus: Bool = true
    public var sendOfflinePacketAfterOnline: Bool = false
    public var markReadAfterAction: Bool = true
    public var useScheduledMessages: Bool = false
    public var sendWithoutSound: AyuSendWithoutSoundOption = .never
    public var suggestGhostModeBeforeViewingStory: Bool = true

    // MARK: History / local archive
    public var saveDeletedMessages: Bool = true
    public var saveMessagesHistory: Bool = true
    public var saveForBots: Bool = false
    public var saveDeletedMedia: Bool = true
    /// Keep view-once and timer photos/videos/voice after they "expire".
    public var saveSelfDestructingMedia: Bool = true
    public var historyRetentionDays: Int32 = 0 // 0 == forever

    // MARK: Chat appearance
    /// Optional text shown before the time of kept deleted / edited messages.
    public var deletedMark: String = ""
    public var editedMark: String = ""
    /// AyuGram-style trash / pencil icons next to the time.
    public var showDeletedIcon: Bool = true
    public var showEditedIcon: Bool = true
    public var showDeletedMessages: Bool = true
    public var semiTransparentDeletedMessages: Bool = false
    public var showMessageSeconds: Bool = false
    public var showPeerId: AyuPeerIdDisplay = .botApi
    public var messageBubbleRadius: Int32 = 16
    /// Avatar corner radius as a percentage of the avatar's size: 50 is a circle, 0 a square.
    public var avatarRoundness: Int32 = 50
    /// AyuAvatarShape raw value; 0 keeps the circle / rounded square.
    public var avatarShape: Int32 = 0
    /// Pastel gradients for letter avatars.
    public var avatarPastelColors: Bool = false
    public var hideAllChatsFolder: Bool = false
    public var disableStories: Bool = false
    public var disableAds: Bool = true
    public var hideNotificationCounters: Bool = false
    public var collapseSimilarChannels: Bool = true

    // MARK: Behaviour
    public var disableOpenLinkWarning: Bool = false
    public var disableGreetingSticker: Bool = false
    public var stickerConfirmation: Bool = false
    public var gifConfirmation: Bool = false
    public var voiceConfirmation: Bool = false
    public var roundConfirmation: Bool = false
    public var unlimitedRecentStickers: Bool = false
    public var localPremium: Bool = false
    /// Show locally added gifts in the user's own profile ("skin changer").
    public var localGifts: Bool = false
    /// Show spoiler text and media without tapping.
    public var revealSpoilers: Bool = false
    /// Strip stacked combining marks ("zalgo") from message text.
    public var filterZalgo: Bool = true
    /// Square message bubbles without the little tail.
    public var removeMessageTail: Bool = false
    /// Hide other people's emoji statuses next to their names.
    public var hidePremiumStatuses: Bool = false
    /// Ignore wallpapers other people set for a chat.
    public var disableCustomBackgrounds: Bool = false
    /// Show reactions under messages, per kind of chat.
    public var showChannelReactions: Bool = true
    public var showGroupReactions: Bool = true
    public var showPrivateReactions: Bool = true
    /// Time (and the trash / pencil icon) on every message, not only on the
    /// last one of a series.
    public var showTimeOnEveryMessage: Bool = true
    /// Transcribe voice messages on the device (Apple speech recognition),
    /// free and without Premium.
    public var localVoiceTranscription: Bool = true
    /// Translate chats with Apple's on-device translator (iOS 18+).
    public var localTranslation: Bool = true
    /// Old-style (non-glass) navigation bars.
    public var classicNavigationBars: Bool = false
    /// Hide your own phone number in your profile and settings.
    public var hideOwnPhoneNumber: Bool = false
    /// 2.5x and 3x playback speeds for voice and round messages.
    public var extendedPlaybackSpeeds: Bool = true
    /// Speed of all interface animations, in percent (100 = normal).
    public var animationSpeed: Int32 = 100
    /// Hide the Premium star next to other people's names.
    public var hidePremiumBadges: Bool = false
    /// Forward without the original author by default.
    public var forwardHideNamesByDefault: Bool = false
    /// Double tap on a message puts the quick reaction.
    public var doubleTapReaction: Bool = true
    /// Ask before starting a call.
    public var callConfirmation: Bool = false
    /// Palette editor: theme colour path -> "aarrggbb".
    public var themeOverrides: [String: String] = [:]
    /// Flat, opaque panels instead of Liquid Glass.
    public var flatPanels: Bool = false
    /// Opacity of flat panels, in percent.
    public var flatPanelsAlpha: Int32 = 92
    /// Corner radius of glass/flat panels, in percent of the default.
    public var panelRoundness: Int32 = 100
    /// Hide link preview cards under messages.
    public var hideLinkPreviews: Bool = false
    /// Tint every Liquid Glass surface with a custom colour.
    public var glassTintEnabled: Bool = false
    public var glassTintColor: Int32 = 0x8B5CF6
    /// Strength of the glass tint, in percent.
    public var glassTintAlpha: Int32 = 35
    /// Extra entries in the message context menu.
    public var showRepeatInContextMenu: Bool = true
    public var showDetailsInContextMenu: Bool = true

    // MARK: Ayu extras (not present in WndrGram Desktop)
    /// Do not let a chat be marked read when the app is opened from a notification.
    public var keepUnreadOnNotificationOpen: Bool = false
    /// Blur the app contents while it sits in the app switcher.
    public var privacyScreenInAppSwitcher: Bool = false
    /// Hide message contents from screenshots and screen recordings.
    public var streamerMode: Bool = false
    /// Require Face ID to reveal the locally archived deleted messages.
    public var lockMessageArchive: Bool = false

    // MARK: Deleted message look
    /// Opacity of kept deleted messages, in percent, when dimming is on.
    public var deletedMessageOpacity: Int32 = 55

    // MARK: Chat list, profile and visual extras
    /// Root chat list title: 0 chats, 1 WndrGram, 2 username, 3 name.
    public var chatListTitleMode: Int32 = 0
    /// Keep the title while connecting / updating.
    public var hideHeaderConnectionStatus: Bool = false
    /// Hide the own emoji status next to the chat list title.
    public var hideHeaderEmojiStatus: Bool = false
    /// Remove the archive row from the chat list.
    public var hideArchiveRow: Bool = false
    /// Hide the tab bar on the chat list (a settings button takes its place).
    public var hideTabBar: Bool = false
    /// Remove the Contacts tab.
    public var hideContactsTab: Bool = false
    /// Remove the Calls tab.
    public var hideCallsTab: Bool = false
    /// Grey dot on avatars of people who are offline.
    public var showOfflineIndicator: Bool = false
    /// Soft glow around round avatars.
    public var avatarGlow: Bool = false
    /// Falling snow over the chat list and chat wallpapers.
    public var snowfall: Bool = false
    /// Compose button without the accent colour.
    public var neutralComposeButton: Bool = false
    /// Swipes never open the story camera.
    public var disableStoryCameraSwipe: Bool = false
    /// Hide drafts that only hold a reply.
    public var hideEmptyDrafts: Bool = false
    /// Hide the proxy sponsor channel in the chat list.
    public var hideProxySponsor: Bool = false
    /// Hide birthday banners and tooltips.
    public var hideBirthdayNotices: Bool = false
    /// Hide the gift button of the message field.
    public var hideGiftButton: Bool = false
    /// Hide AI buttons (message editor, summaries).
    public var hideAIControls: Bool = false
    /// Hide the "bot manages this chat" bar.
    public var hideAutomationBanners: Bool = false
    /// Hide joins, pins, title changes and similar service messages.
    public var hideServiceMessages: Bool = false
    /// Data centre in profiles.
    public var showProfileDC: Bool = false
    /// Registration date (exact or estimated by id) in profiles.
    public var showRegistrationDate: Bool = false
    /// Creation date of groups and channels.
    public var showChatCreationDate: Bool = false
    /// Mark mutual contacts in profiles.
    public var showMutualContact: Bool = false
    /// "N hours ago" instead of "today at".
    public var relativeLastSeen: Bool = false
    /// Hide verification marks issued by third parties.
    public var hideThirdPartyVerification: Bool = false
    /// Hide phone numbers of non-contacts in chat titles.
    public var hidePhoneInChatTitle: Bool = false
    /// Local-only look of the own profile (below).
    public var localProfileEnabled: Bool = false
    public var localProfilePhone: String = ""
    public var localProfileId: String = ""
    public var localProfileRating: String = ""
    /// Comma separated.
    public var localProfileUsernames: String = ""
    public var localProfileLabel: String = ""
    /// In GRAM, for example 12.5.
    public var localProfileBalance: String = ""
    /// Local verification badge next to the own name.
    public var localProfileVerified: Bool = false
    /// Up to 500 accounts.
    public var raiseAccountLimit: Bool = false
    /// "Add account" at the top of the settings.
    public var addAccountOnTop: Bool = false

    // MARK: Chat and media extras
    /// "via @bot" next to names.
    public var hideViaBot: Bool = false
    /// Date of the original message in forwards.
    public var showForwardDate: Bool = false
    /// Poll results without voting.
    public var showPollResultsBeforeVoting: Bool = false
    /// Forward counter of channel posts.
    public var showChannelForwardCount: Bool = false
    /// Channel posts as wide as the screen.
    public var wideChannelPosts: Bool = false
    /// Hide the mute button under channels.
    public var hideChannelBottomButton: Bool = false
    /// Replies in the theme colour only.
    public var disableColoredReplies: Bool = false
    /// Hide paid (star) reactions.
    public var hidePaidReactions: Bool = false
    /// Ask before reacting in a chat that was not joined.
    public var confirmReactionsInUnjoinedChats: Bool = false
    /// Ask before opening t.me links.
    public var confirmTelegramLinks: Bool = false
    /// "To the start" in the menu of the chat avatar.
    public var jumpToStartInChatMenu: Bool = false
    /// Select all messages of an author.
    public var selectAuthorMessages: Bool = false
    /// Long press on a bot button copies it.
    public var copyBotButtons: Bool = false
    /// "Hide this person" in the message menu.
    public var hideUsersInContextMenu: Bool = false
    /// Hide messages from blocked people in groups.
    public var hideBlockedMessages: Bool = false
    /// Lift copy protection on this device.
    public var allowProtectedContent: Bool = false
    /// Hide the time of stickers.
    public var hideStickerTime: Bool = false
    /// No trending or group sticker packs in the panel.
    public var onlyAddedStickers: Bool = false
    /// No trending sticker and emoji packs.
    public var hideTrendingPacks: Bool = false
    /// Scrubber for GIFs in the gallery.
    public var gifScrubber: Bool = false
    /// Copy photo / video frame in the gallery menu.
    public var copyMediaInGallery: Bool = false
    /// Voice messages record from the built-in microphone.
    public var forceBuiltInMicrophone: Bool = false
    /// Do not play the next voice message.
    public var disableVoiceAutoplay: Bool = false
    /// Pause voice messages in the background.
    public var pauseVoiceInBackground: Bool = false
    /// Send a music file as a voice message.
    public var audioToVoiceInContextMenu: Bool = false
    /// Speed of file downloads.
    public var showTransferSpeed: Bool = false
    /// More upload parts in flight.
    public var uploadBoost: Bool = false
    /// Calls through TCP relays, no P2P.
    public var callsUseTCP: Bool = false
    /// Sticker size in chats, in percent.
    public var stickerScale: Int32 = 100
    /// Corner radius of stickers in chats, in points.
    public var stickerCornerRadius: Int32 = 0
    /// Double tap seek in videos, in seconds (0 turns it off).
    public var doubleTapSeekSeconds: Int32 = 15
    /// Extra parallel download parts: 0 off, 1 medium, 2 high.
    public var downloadBoost: Int32 = 0
    /// Camera a round video starts with: 0 front, 1 rear, 2 the last one used.
    public var roundVideoCamera: Int32 = 0
    public var lastRoundVideoCameraIsRear: Bool = false
    /// People whose messages are hidden in groups on this device.
    public var hiddenPeerIds: [Int64] = []
    /// Regular expression; incoming messages matching it are hidden.
    public var messageFilterPattern: String = ""
    public var messageFilterInPrivateChats: Bool = false

    public var ghostModeActive: Bool = false

    public init() {}

    // Explicit decoder so a missing or unknown key never fails the whole file.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AyuSettingsData()
        func b(_ key: CodingKeys, _ fallback: Bool) -> Bool {
            return ((try? c.decodeIfPresent(Bool.self, forKey: key)) ?? nil) ?? fallback
        }
        func i(_ key: CodingKeys, _ fallback: Int32) -> Int32 {
            return ((try? c.decodeIfPresent(Int32.self, forKey: key)) ?? nil) ?? fallback
        }
        func s(_ key: CodingKeys, _ fallback: String) -> String {
            return ((try? c.decodeIfPresent(String.self, forKey: key)) ?? nil) ?? fallback
        }

        self.sendReadMessages = b(.sendReadMessages, d.sendReadMessages)
        self.sendReadStories = b(.sendReadStories, d.sendReadStories)
        self.sendOnlinePackets = b(.sendOnlinePackets, d.sendOnlinePackets)
        self.sendUploadProgress = b(.sendUploadProgress, d.sendUploadProgress)
        self.sendTypingStatus = b(.sendTypingStatus, d.sendTypingStatus)
        self.sendOfflinePacketAfterOnline = b(.sendOfflinePacketAfterOnline, d.sendOfflinePacketAfterOnline)
        self.markReadAfterAction = b(.markReadAfterAction, d.markReadAfterAction)
        self.useScheduledMessages = b(.useScheduledMessages, d.useScheduledMessages)
        self.sendWithoutSound = AyuSendWithoutSoundOption(rawValue: i(.sendWithoutSound, d.sendWithoutSound.rawValue)) ?? d.sendWithoutSound
        self.suggestGhostModeBeforeViewingStory = b(.suggestGhostModeBeforeViewingStory, d.suggestGhostModeBeforeViewingStory)

        self.saveDeletedMessages = b(.saveDeletedMessages, d.saveDeletedMessages)
        self.saveMessagesHistory = b(.saveMessagesHistory, d.saveMessagesHistory)
        self.saveForBots = b(.saveForBots, d.saveForBots)
        self.saveDeletedMedia = b(.saveDeletedMedia, d.saveDeletedMedia)
        self.saveSelfDestructingMedia = b(.saveSelfDestructingMedia, d.saveSelfDestructingMedia)
        self.historyRetentionDays = i(.historyRetentionDays, d.historyRetentionDays)

        // The old default was a broom emoji; the icon replaces it now.
        let storedDeletedMark = s(.deletedMark, d.deletedMark)
        self.deletedMark = storedDeletedMark == "\u{1F9F9}" ? "" : storedDeletedMark
        self.showDeletedIcon = b(.showDeletedIcon, d.showDeletedIcon)
        self.showEditedIcon = b(.showEditedIcon, d.showEditedIcon)
        self.editedMark = s(.editedMark, d.editedMark)
        self.showDeletedMessages = b(.showDeletedMessages, d.showDeletedMessages)
        self.semiTransparentDeletedMessages = b(.semiTransparentDeletedMessages, d.semiTransparentDeletedMessages)
        self.showMessageSeconds = b(.showMessageSeconds, d.showMessageSeconds)
        self.showPeerId = AyuPeerIdDisplay(rawValue: i(.showPeerId, d.showPeerId.rawValue)) ?? d.showPeerId
        self.messageBubbleRadius = i(.messageBubbleRadius, d.messageBubbleRadius)
        self.avatarShape = max(0, min(9, i(.avatarShape, d.avatarShape)))
        self.avatarPastelColors = b(.avatarPastelColors, d.avatarPastelColors)
        self.avatarRoundness = max(0, min(50, i(.avatarRoundness, d.avatarRoundness)))
        self.hideAllChatsFolder = b(.hideAllChatsFolder, d.hideAllChatsFolder)
        self.disableStories = b(.disableStories, d.disableStories)
        self.disableAds = b(.disableAds, d.disableAds)
        self.hideNotificationCounters = b(.hideNotificationCounters, d.hideNotificationCounters)
        self.collapseSimilarChannels = b(.collapseSimilarChannels, d.collapseSimilarChannels)

        self.disableOpenLinkWarning = b(.disableOpenLinkWarning, d.disableOpenLinkWarning)
        self.disableGreetingSticker = b(.disableGreetingSticker, d.disableGreetingSticker)
        self.stickerConfirmation = b(.stickerConfirmation, d.stickerConfirmation)
        self.gifConfirmation = b(.gifConfirmation, d.gifConfirmation)
        self.voiceConfirmation = b(.voiceConfirmation, d.voiceConfirmation)
        self.roundConfirmation = b(.roundConfirmation, d.roundConfirmation)
        self.unlimitedRecentStickers = b(.unlimitedRecentStickers, d.unlimitedRecentStickers)
        self.localPremium = b(.localPremium, d.localPremium)
        self.localGifts = b(.localGifts, d.localGifts)
        self.revealSpoilers = b(.revealSpoilers, d.revealSpoilers)
        self.filterZalgo = b(.filterZalgo, d.filterZalgo)
        self.removeMessageTail = b(.removeMessageTail, d.removeMessageTail)
        self.hidePremiumStatuses = b(.hidePremiumStatuses, d.hidePremiumStatuses)
        self.disableCustomBackgrounds = b(.disableCustomBackgrounds, d.disableCustomBackgrounds)
        self.showChannelReactions = b(.showChannelReactions, d.showChannelReactions)
        self.showGroupReactions = b(.showGroupReactions, d.showGroupReactions)
        self.showPrivateReactions = b(.showPrivateReactions, d.showPrivateReactions)
        self.showTimeOnEveryMessage = b(.showTimeOnEveryMessage, d.showTimeOnEveryMessage)
        self.localVoiceTranscription = b(.localVoiceTranscription, d.localVoiceTranscription)
        self.localTranslation = b(.localTranslation, d.localTranslation)
        self.classicNavigationBars = b(.classicNavigationBars, d.classicNavigationBars)
        self.hideOwnPhoneNumber = b(.hideOwnPhoneNumber, d.hideOwnPhoneNumber)
        self.extendedPlaybackSpeeds = b(.extendedPlaybackSpeeds, d.extendedPlaybackSpeeds)
        self.animationSpeed = max(25, min(300, i(.animationSpeed, d.animationSpeed)))
        self.hidePremiumBadges = b(.hidePremiumBadges, d.hidePremiumBadges)
        self.forwardHideNamesByDefault = b(.forwardHideNamesByDefault, d.forwardHideNamesByDefault)
        self.doubleTapReaction = b(.doubleTapReaction, d.doubleTapReaction)
        self.callConfirmation = b(.callConfirmation, d.callConfirmation)
        self.themeOverrides = ((try? c.decodeIfPresent([String: String].self, forKey: .themeOverrides)) ?? nil) ?? d.themeOverrides
        self.flatPanels = b(.flatPanels, d.flatPanels)
        self.flatPanelsAlpha = max(0, min(100, i(.flatPanelsAlpha, d.flatPanelsAlpha)))
        self.panelRoundness = max(0, min(100, i(.panelRoundness, d.panelRoundness)))
        self.hideLinkPreviews = b(.hideLinkPreviews, d.hideLinkPreviews)
        self.glassTintEnabled = b(.glassTintEnabled, d.glassTintEnabled)
        self.glassTintColor = i(.glassTintColor, d.glassTintColor)
        self.glassTintAlpha = max(0, min(100, i(.glassTintAlpha, d.glassTintAlpha)))
        self.showRepeatInContextMenu = b(.showRepeatInContextMenu, d.showRepeatInContextMenu)
        self.showDetailsInContextMenu = b(.showDetailsInContextMenu, d.showDetailsInContextMenu)

        self.keepUnreadOnNotificationOpen = b(.keepUnreadOnNotificationOpen, d.keepUnreadOnNotificationOpen)
        self.privacyScreenInAppSwitcher = b(.privacyScreenInAppSwitcher, d.privacyScreenInAppSwitcher)
        self.streamerMode = b(.streamerMode, d.streamerMode)
        self.lockMessageArchive = b(.lockMessageArchive, d.lockMessageArchive)

        self.deletedMessageOpacity = max(10, min(100, i(.deletedMessageOpacity, d.deletedMessageOpacity)))

        self.chatListTitleMode = max(0, min(3, i(.chatListTitleMode, d.chatListTitleMode)))
        self.hideHeaderConnectionStatus = b(.hideHeaderConnectionStatus, d.hideHeaderConnectionStatus)
        self.hideHeaderEmojiStatus = b(.hideHeaderEmojiStatus, d.hideHeaderEmojiStatus)
        self.hideArchiveRow = b(.hideArchiveRow, d.hideArchiveRow)
        self.hideTabBar = b(.hideTabBar, d.hideTabBar)
        self.hideContactsTab = b(.hideContactsTab, d.hideContactsTab)
        self.hideCallsTab = b(.hideCallsTab, d.hideCallsTab)
        self.showOfflineIndicator = b(.showOfflineIndicator, d.showOfflineIndicator)
        self.avatarGlow = b(.avatarGlow, d.avatarGlow)
        self.snowfall = b(.snowfall, d.snowfall)
        self.neutralComposeButton = b(.neutralComposeButton, d.neutralComposeButton)
        self.disableStoryCameraSwipe = b(.disableStoryCameraSwipe, d.disableStoryCameraSwipe)
        self.hideEmptyDrafts = b(.hideEmptyDrafts, d.hideEmptyDrafts)
        self.hideProxySponsor = b(.hideProxySponsor, d.hideProxySponsor)
        self.hideBirthdayNotices = b(.hideBirthdayNotices, d.hideBirthdayNotices)
        self.hideGiftButton = b(.hideGiftButton, d.hideGiftButton)
        self.hideAIControls = b(.hideAIControls, d.hideAIControls)
        self.hideAutomationBanners = b(.hideAutomationBanners, d.hideAutomationBanners)
        self.hideServiceMessages = b(.hideServiceMessages, d.hideServiceMessages)
        self.showProfileDC = b(.showProfileDC, d.showProfileDC)
        self.showRegistrationDate = b(.showRegistrationDate, d.showRegistrationDate)
        self.showChatCreationDate = b(.showChatCreationDate, d.showChatCreationDate)
        self.showMutualContact = b(.showMutualContact, d.showMutualContact)
        self.relativeLastSeen = b(.relativeLastSeen, d.relativeLastSeen)
        self.hideThirdPartyVerification = b(.hideThirdPartyVerification, d.hideThirdPartyVerification)
        self.hidePhoneInChatTitle = b(.hidePhoneInChatTitle, d.hidePhoneInChatTitle)
        self.localProfileEnabled = b(.localProfileEnabled, d.localProfileEnabled)
        self.localProfilePhone = s(.localProfilePhone, d.localProfilePhone)
        self.localProfileId = s(.localProfileId, d.localProfileId)
        self.localProfileRating = s(.localProfileRating, d.localProfileRating)
        self.localProfileUsernames = s(.localProfileUsernames, d.localProfileUsernames)
        self.localProfileLabel = s(.localProfileLabel, d.localProfileLabel)
        self.localProfileBalance = s(.localProfileBalance, d.localProfileBalance)
        self.localProfileVerified = b(.localProfileVerified, d.localProfileVerified)
        self.raiseAccountLimit = b(.raiseAccountLimit, d.raiseAccountLimit)
        self.addAccountOnTop = b(.addAccountOnTop, d.addAccountOnTop)

        self.hideViaBot = b(.hideViaBot, d.hideViaBot)
        self.showForwardDate = b(.showForwardDate, d.showForwardDate)
        self.showPollResultsBeforeVoting = b(.showPollResultsBeforeVoting, d.showPollResultsBeforeVoting)
        self.showChannelForwardCount = b(.showChannelForwardCount, d.showChannelForwardCount)
        self.wideChannelPosts = b(.wideChannelPosts, d.wideChannelPosts)
        self.hideChannelBottomButton = b(.hideChannelBottomButton, d.hideChannelBottomButton)
        self.disableColoredReplies = b(.disableColoredReplies, d.disableColoredReplies)
        self.hidePaidReactions = b(.hidePaidReactions, d.hidePaidReactions)
        self.confirmReactionsInUnjoinedChats = b(.confirmReactionsInUnjoinedChats, d.confirmReactionsInUnjoinedChats)
        self.confirmTelegramLinks = b(.confirmTelegramLinks, d.confirmTelegramLinks)
        self.jumpToStartInChatMenu = b(.jumpToStartInChatMenu, d.jumpToStartInChatMenu)
        self.selectAuthorMessages = b(.selectAuthorMessages, d.selectAuthorMessages)
        self.copyBotButtons = b(.copyBotButtons, d.copyBotButtons)
        self.hideUsersInContextMenu = b(.hideUsersInContextMenu, d.hideUsersInContextMenu)
        self.hideBlockedMessages = b(.hideBlockedMessages, d.hideBlockedMessages)
        self.allowProtectedContent = b(.allowProtectedContent, d.allowProtectedContent)
        self.hideStickerTime = b(.hideStickerTime, d.hideStickerTime)
        self.onlyAddedStickers = b(.onlyAddedStickers, d.onlyAddedStickers)
        self.hideTrendingPacks = b(.hideTrendingPacks, d.hideTrendingPacks)
        self.gifScrubber = b(.gifScrubber, d.gifScrubber)
        self.copyMediaInGallery = b(.copyMediaInGallery, d.copyMediaInGallery)
        self.forceBuiltInMicrophone = b(.forceBuiltInMicrophone, d.forceBuiltInMicrophone)
        self.disableVoiceAutoplay = b(.disableVoiceAutoplay, d.disableVoiceAutoplay)
        self.pauseVoiceInBackground = b(.pauseVoiceInBackground, d.pauseVoiceInBackground)
        self.audioToVoiceInContextMenu = b(.audioToVoiceInContextMenu, d.audioToVoiceInContextMenu)
        self.showTransferSpeed = b(.showTransferSpeed, d.showTransferSpeed)
        self.uploadBoost = b(.uploadBoost, d.uploadBoost)
        self.callsUseTCP = b(.callsUseTCP, d.callsUseTCP)
        self.messageFilterInPrivateChats = b(.messageFilterInPrivateChats, d.messageFilterInPrivateChats)
        self.lastRoundVideoCameraIsRear = b(.lastRoundVideoCameraIsRear, d.lastRoundVideoCameraIsRear)
        self.stickerScale = max(25, min(200, i(.stickerScale, d.stickerScale)))
        self.stickerCornerRadius = max(0, min(60, i(.stickerCornerRadius, d.stickerCornerRadius)))
        self.doubleTapSeekSeconds = max(0, min(60, i(.doubleTapSeekSeconds, d.doubleTapSeekSeconds)))
        self.downloadBoost = max(0, min(2, i(.downloadBoost, d.downloadBoost)))
        self.roundVideoCamera = max(0, min(2, i(.roundVideoCamera, d.roundVideoCamera)))
        self.hiddenPeerIds = ((try? c.decodeIfPresent([Int64].self, forKey: .hiddenPeerIds)) ?? nil) ?? d.hiddenPeerIds
        self.messageFilterPattern = s(.messageFilterPattern, d.messageFilterPattern)

        self.ghostModeActive = b(.ghostModeActive, d.ghostModeActive)
    }
}

public extension AyuSettingsData {
    /// Ghost mode is "on" exactly when every outgoing presence signal is muted.
    /// Derived rather than stored, so toggling an individual switch updates it.
    var isGhostModeEnabled: Bool {
        return !self.sendReadMessages
            && !self.sendOnlinePackets
            && !self.sendUploadProgress
            && !self.sendTypingStatus
            && !self.sendReadStories
    }

    mutating func setGhostMode(_ enabled: Bool) {
        self.sendReadMessages = !enabled
        self.sendOnlinePackets = !enabled
        self.sendUploadProgress = !enabled
        self.sendTypingStatus = !enabled
        self.sendReadStories = !enabled
        self.ghostModeActive = enabled
    }
}
