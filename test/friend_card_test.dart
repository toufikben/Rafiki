import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/social/friend_card.dart';

void main() {
  const card = FriendCard(
    name: 'رفيق',
    lookSeed: 12345,
    outfitJson: '{"h":"party"}',
    gender: 'f',
    personality: 'playful',
  );

  test('a card survives the trip through a link', () {
    final back = FriendCard.parse(card.link)!;
    expect(back.name, 'رفيق');
    expect(back.lookSeed, 12345);
    expect(back.outfitJson, '{"h":"party"}');
    expect(back.gender, 'f');
    expect(back.personality, 'playful');
  });

  test('a code pasted inside a chat message is found', () {
    final msg = 'Rafi wants to play! Open this: ${card.link} 🐾';
    expect(FriendCard.parse(msg)?.name, 'رفيق');
    expect(FriendCard.parse(card.code)?.lookSeed, 12345);
  });

  test('nonsense is rejected', () {
    expect(FriendCard.parse('hello there'), isNull);
    expect(FriendCard.parse('animai://visit/AAAAAAAAAAAAAAAAAAAA'), isNull);
  });

  test('friends are remembered with their visit count', () async {
    final dir = await Directory.systemTemp.createTemp('friends');
    final store =
        FriendsStore(fileProvider: () async => File('${dir.path}/f.json'));
    expect((await store.visit(card)).visits, 1);
    expect((await store.visit(card)).visits, 2);
    final again =
        FriendsStore(fileProvider: () async => File('${dir.path}/f.json'));
    await again.load();
    expect(again.friends.single.visits, 2);
    await dir.delete(recursive: true);
  });
}
