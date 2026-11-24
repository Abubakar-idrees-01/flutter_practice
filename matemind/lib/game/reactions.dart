/// Quick reactions players can send during a game (also used online later).
const reactionEmojis = ['👍', '😮', '😂', '🔥', '🤔', '😅', '😎', '🙏'];

const reactionPhrases = [
  'Good luck!',
  'Nice move!',
  'Oops…',
  'Well played',
  'Good game',
  'Thanks!',
];

/// True for a single emoji (shown bigger in a speech bubble).
bool isEmojiOnly(String text) => reactionEmojis.contains(text);
