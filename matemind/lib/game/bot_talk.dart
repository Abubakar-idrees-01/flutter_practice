import 'dart:math';

import 'reactions.dart';

/// Moments a bot may comment on.
enum BotMoment {
  greet,
  youBlundered,
  youSlipped,
  youPlayedWell,
  botCaptures,
  botChecks,
  botSeesMate,
  botWinning,
  botLosing,
  botWins,
  botLoses,
  draw,
  acceptsDraw,
  declinesDraw,
  thanks,
  laughs,
  generic,
}

/// Each bot's personality, as things it says.
const Map<String, Map<BotMoment, List<String>>> _lines = {
  'Pip': {
    BotMoment.greet: ['Hi! I just learned how the horse moves 🐴', 'Hello! Please go easy on me 🙈'],
    BotMoment.youBlundered: ['Oh! Is that for me? Thank you! 🎁', 'Wait… can I take that?'],
    BotMoment.youSlipped: ['Hmm, I think I see something!'],
    BotMoment.youPlayedWell: ['Wow, how did you see that?', 'You are so good at this!'],
    BotMoment.botCaptures: ['Yum! 😋', 'I took one!'],
    BotMoment.botChecks: ['Check! Did I say that right?'],
    BotMoment.botSeesMate: ['Oh oh oh, I think I can win!'],
    BotMoment.botWinning: ['Am I… winning? 😮'],
    BotMoment.botLosing: ['Uh oh… 😅', 'This is hard!'],
    BotMoment.botWins: ['I won?! Yay! 🎉'],
    BotMoment.botLoses: ['Good game! You are really good!', 'Can we play again? 🙂'],
    BotMoment.draw: ['A draw! That is like both winning, right?'],
    BotMoment.acceptsDraw: ['Yes please! 🤝'],
    BotMoment.declinesDraw: ['No thank you, I want to keep playing!'],
    BotMoment.thanks: ['Thank you! 😊'],
    BotMoment.laughs: ['Hehe 😄'],
    BotMoment.generic: ['🙂', 'Hmm…'],
  },
  'Rosa': {
    BotMoment.greet: ['Hey! Let\'s have fun ☀️', 'Ready when you are! 😊'],
    BotMoment.youBlundered: ['Ooh, I\'ll take that, thanks! 😄', 'Was that on purpose? 😅'],
    BotMoment.youSlipped: ['Hmm, interesting choice…'],
    BotMoment.youPlayedWell: ['Nice one! 👏', 'Okay, that was clever.'],
    BotMoment.botCaptures: ['Gotcha! 😄', 'Mine now!'],
    BotMoment.botChecks: ['Check! Watch your king 👑'],
    BotMoment.botSeesMate: ['I think I see a pretty finish…'],
    BotMoment.botWinning: ['Things are going my way! 🌸'],
    BotMoment.botLosing: ['Oof, I\'m in trouble 😬', 'Okay okay, you\'re good.'],
    BotMoment.botWins: ['Yay! Good game though! 💐'],
    BotMoment.botLoses: ['Well played! Rematch? 😊'],
    BotMoment.draw: ['A draw! Fair and square 🤝'],
    BotMoment.acceptsDraw: ['Sure, let\'s call it a draw 🤝'],
    BotMoment.declinesDraw: ['Not yet! I still want to play 😄'],
    BotMoment.thanks: ['Aww thanks! 💕'],
    BotMoment.laughs: ['Haha 😂'],
    BotMoment.generic: ['😊', 'Let\'s go!'],
  },
  'Atlas': {
    BotMoment.greet: ['Good luck. Let\'s play a clean game.', 'Hello. May the better plan win.'],
    BotMoment.youBlundered: ['That looks like a mistake. I\'ll take it.', 'You left something loose there.'],
    BotMoment.youSlipped: ['Not the most accurate move.'],
    BotMoment.youPlayedWell: ['Solid move.', 'Good. That\'s how it\'s done.'],
    BotMoment.botCaptures: ['Material is material.', 'Thank you.'],
    BotMoment.botChecks: ['Check.'],
    BotMoment.botSeesMate: ['I believe this is the end.'],
    BotMoment.botWinning: ['My position is better now.'],
    BotMoment.botLosing: ['You\'re playing well. I need to be careful.'],
    BotMoment.botWins: ['Good game. Keep practising.'],
    BotMoment.botLoses: ['Well played. You earned that.'],
    BotMoment.draw: ['A fair result.'],
    BotMoment.acceptsDraw: ['Agreed. A fair result.'],
    BotMoment.declinesDraw: ['No, there\'s still play here.'],
    BotMoment.thanks: ['Thank you.'],
    BotMoment.laughs: ['Ha.'],
    BotMoment.generic: ['👍'],
  },
  'Viktor': {
    BotMoment.greet: ['Let\'s see what you\'ve got.', 'I hope you like tactics.'],
    BotMoment.youBlundered: ['A free piece? Don\'t mind if I do.', 'Did you check that move twice? 😏'],
    BotMoment.youSlipped: ['Careless. I noticed.'],
    BotMoment.youPlayedWell: ['Hmm. Not bad at all.', 'Okay, you surprised me.'],
    BotMoment.botCaptures: ['Too easy.', 'That piece was hanging.'],
    BotMoment.botChecks: ['Check. Your move.'],
    BotMoment.botSeesMate: ['Count the moves. It\'s over.'],
    BotMoment.botWinning: ['You\'re in trouble now.'],
    BotMoment.botLosing: ['Impressive. But I\'m not done.'],
    BotMoment.botWins: ['GG. Come back stronger.'],
    BotMoment.botLoses: ['Well played. You beat me fair.'],
    BotMoment.draw: ['A draw. Next time I win.'],
    BotMoment.acceptsDraw: ['Fine. Draw.'],
    BotMoment.declinesDraw: ['A draw? Not a chance.'],
    BotMoment.thanks: ['Sure.'],
    BotMoment.laughs: ['😏'],
    BotMoment.generic: ['🤔', 'Interesting.'],
  },
  'Nova': {
    BotMoment.greet: ['May the best moves win.', 'Show me your best chess.'],
    BotMoment.youBlundered: ['That move has a flaw. Let me show you.', 'A costly slip.'],
    BotMoment.youSlipped: ['There was something stronger.'],
    BotMoment.youPlayedWell: ['Precise. I respect that.', 'Excellent move.'],
    BotMoment.botCaptures: ['Calculated.', 'The position demanded it.'],
    BotMoment.botChecks: ['Check.'],
    BotMoment.botSeesMate: ['Mate is forced now.'],
    BotMoment.botWinning: ['The balance has tipped.'],
    BotMoment.botLosing: ['Remarkable play. I am under pressure.'],
    BotMoment.botWins: ['Good game. Review it — you will learn a lot.'],
    BotMoment.botLoses: ['Brilliant. You played like a master.'],
    BotMoment.draw: ['A well-fought draw.'],
    BotMoment.acceptsDraw: ['I accept. Well played.'],
    BotMoment.declinesDraw: ['I decline. The game goes on.'],
    BotMoment.thanks: ['You are welcome.'],
    BotMoment.laughs: ['🙂'],
    BotMoment.generic: ['…'],
  },
};

/// Picks something for [botName] to say at [moment], or null if it has
/// nothing for it.
String? botLine(String botName, BotMoment moment, Random random) {
  final options = _lines[botName]?[moment];
  if (options == null || options.isEmpty) return null;
  return options[random.nextInt(options.length)];
}

/// How a bot answers a reaction the player sent.
BotMoment replyMomentFor(String reaction) => switch (reaction) {
      'Good luck!' || 'Nice move!' || 'Well played' || 'Good game' || '👍' || '🙏' =>
        BotMoment.thanks,
      '😂' || '😅' || 'Oops…' => BotMoment.laughs,
      _ => isEmojiOnly(reaction) ? BotMoment.generic : BotMoment.thanks,
    };
