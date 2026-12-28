import 'dart:collection';

import 'package:PiliPlus/grpc/bilibili/main/community/reply/v1.pb.dart';
import 'package:PiliPlus/pages/video/reply_reply/tree.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';

ReplyInfo _reply(int id, int parent, int dialog) => ReplyInfo(
  id: Int64(id),
  parent: Int64(parent),
  dialog: Int64(dialog),
  ctime: Int64(id),
);

ReplyTree _build(List<ReplyInfo> replies) => ReplyTree.build(
  data: replies,
  seen: HashSet<Int64>.from(replies.map((e) => e.id)),
  rootId: Int64.ZERO,
  removed: {},
);

void main() {
  test('parent reply member survives protobuf round trip', () {
    final reply = ReplyInfo(
      id: Int64(2),
      parentReplyMember: Member(name: 'parent'),
    );
    final decoded = ReplyInfo.fromBuffer(reply.writeToBuffer());
    expect(decoded.hasParentReplyMember(), isTrue);
    expect(decoded.parentReplyMember.name, 'parent');
  });

  test('builds DFS order and depth from parent links', () {
    final tree = _build([
      _reply(1, 0, 1),
      _reply(2, 1, 1),
      _reply(3, 2, 2),
    ]);
    expect(tree.map((e) => e.reply.id).toList(), [
      Int64(1),
      Int64(2),
      Int64(3),
    ]);
    expect(tree.map((e) => e.depth).toList(), [0, 1, 2]);
  });

  test('collapse hides descendants and expand restores them', () {
    final tree = _build([
      _reply(1, 0, 1),
      _reply(2, 1, 1),
      _reply(3, 2, 2),
    ]);
    expect(tree.toggleCollapse(0), 2);
    expect(tree.length, 1);
    expect(tree.toggleCollapse(0), 2);
    expect(tree.length, 3);
  });

  test('missing parent gets a placeholder node with its reply attached', () {
    final tree = _build([_reply(2, 1, 1)]);
    expect(tree.length, 2);
    expect(tree[0].reply.id, Int64(1));
    expect(tree[0].reason, ReasonType.deleted);
    expect(tree[1].depth, 1);
    expect(tree[1].reply.id, Int64(2));
  });
}
