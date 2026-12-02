import Foundation
import Postbox
import AyuSettings

/// A forward of a protected text message goes out as a copy: the server would
/// refuse the forward itself.
func ayuCopyProtectedForward(transaction: Transaction, message: EnqueueMessage) -> EnqueueMessage {
    guard AyuSettings.current.allowProtectedContent, case let .forward(source, threadId, _, attributes, correlationId) = message else {
        return message
    }
    guard let sourceMessage = transaction.getMessage(source), sourceMessage.isServerCopyProtected(), !sourceMessage.isForwardProtected() else {
        return message
    }
    var copyAttributes: [MessageAttribute] = attributes.filter { attribute in
        return attribute is OutgoingScheduleInfoMessageAttribute || attribute is NotificationInfoMessageAttribute
    }
    if let entities = sourceMessage.textEntitiesAttribute {
        copyAttributes.append(entities)
    }
    return .message(text: sourceMessage.text, attributes: copyAttributes, inlineStickers: [:], mediaReference: nil, threadId: threadId, replyToMessageId: nil, replyToStoryId: nil, localGroupingKey: nil, correlationId: correlationId, bubbleUpEmojiOrStickersets: [])
}
