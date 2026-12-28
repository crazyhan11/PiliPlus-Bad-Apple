import 'dart:collection';

import 'package:PiliPlus/grpc/bilibili/main/community/reply/v1.pb.dart'
    show ReplyInfo, DetailListReply, Mode;
import 'package:PiliPlus/grpc/reply.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/pages/common/publish/publish_route.dart';
import 'package:PiliPlus/pages/common/reply_controller.dart';
import 'package:PiliPlus/pages/video/reply_new/view.dart';
import 'package:PiliPlus/pages/video/reply_reply/tree.dart';
import 'package:PiliPlus/utils/id_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:extended_nested_scroll_view/extended_nested_scroll_view.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

class VideoReplyReplyController extends ReplyController
    with GetSingleTickerProviderStateMixin {
  VideoReplyReplyController({
    required this.hasRoot,
    required this.id,
    required this.oid,
    required this.rpid,
    required this.dialog,
    required this.replyType,
  });
  final int? dialog;
  int? id;
  // 视频aid 请求时使用的oid
  int oid;
  // rpid 请求楼中楼回复
  int rpid;
  int replyType;

  bool hasRoot = false;
  final firstFloor = Rxn<ReplyInfo>();
  final replyTree = Rxn<ReplyTree>();
  final showReplyTree = false.obs;
  bool _loadingAllForTree = false;

  void buildTree() {
    final data = loadingState.value.dataOrNull;
    if (data == null || data.isEmpty) return;
    final seen = HashSet<Int64>();
    data.retainWhere((item) => seen.add(item.id));
    replyTree.value = ReplyTree.build(
      data: data,
      seen: seen,
      rootId: firstFloor.value?.id ?? data.first.root,
      removed: const {},
      foldDepth: Pref.foldDepth,
    );
    showReplyTree.value = true;
  }

  Future<void> loadAllForTree() async {
    if (_loadingAllForTree) return;
    _loadingAllForTree = true;
    SmartDialog.showLoading(msg: '正在加载全部回复');
    try {
      for (var round = 0; round < 50 && !isEnd; round++) {
        while (isLoading) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        final before = loadingState.value.dataOrNull?.length ?? 0;
        await onLoadMore();
        final after = loadingState.value.dataOrNull?.length ?? 0;
        if (!isEnd && after <= before) {
          SmartDialog.showToast('加载中断，请稍后重试');
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      if (!isEnd) {
        SmartDialog.showToast('回复较多，请继续加载或稍后重试');
        return;
      }
      buildTree();
    } finally {
      _loadingAllForTree = false;
      SmartDialog.dismiss(status: SmartStatus.loading);
    }
  }

  void toggleTreeCollapse(int index) {
    replyTree
      ..value?.toggleCollapse(index)
      ..refresh();
  }

  int treeIndexOfReply(ReplyInfo reply) {
    final tree = replyTree.value;
    return tree == null
        ? -1
        : tree.toList().indexWhere((node) => identical(node.reply, reply));
  }

  @override
  void onRemove(int index, ReplyInfo item, int? subIndex) {
    final tree = replyTree.value;
    if (tree != null) {
      final treeIndex = treeIndexOfReply(item);
      if (treeIndex != -1) tree.remove(treeIndex);
    }
    super.onRemove(index, item, subIndex);
    if (tree != null) replyTree.refresh();
  }

  final index = RxnInt();

  final listController = ListController();

  AnimationController? _controller;
  AnimationController get animController => _controller ??= AnimationController(
    duration: const Duration(milliseconds: 1000),
    vsync: this,
  );

  late final horizontalPreview = Pref.horizontalPreview;

  @override
  dynamic get sourceId => replyType == 1 ? IdUtils.av2bv(oid) : oid;

  @override
  void onInit() {
    super.onInit();
    mode = Mode.MAIN_LIST_TIME;
    queryData();
  }

  @override
  List<ReplyInfo>? getDataList(response) {
    return dialog != null ? response.replies : response.root.replies;
  }

  @override
  bool customHandleResponse(bool isRefresh, Success response) {
    final data = response.response;

    subjectControl = data.subjectControl;
    upMid ??= data.subjectControl.upMid;
    paginationReply = data.paginationReply;
    isEnd = data.cursor.isEnd;

    // reply2Reply // isDialogue.not
    if (data is DetailListReply) {
      count.value = data.root.count.toInt();
      if (isRefresh && !hasRoot) {
        firstFloor.value ??= data.root;
      }
      if (id != null) {
        setIndexById(Int64(id!), data.root.replies);
        id = null;
      }
    }

    return false;
  }

  bool setIndexById(Int64 id64, [List<ReplyInfo>? replies]) {
    final index = (replies ?? loadingState.value.data!).indexWhere(
      (item) => item.id == id64,
    );
    if (index != -1) {
      this.index.value = index;
      jumpToItem(index);
      return true;
    }
    return false;
  }

  ExtendedNestedScrollController? nestedController;

  @pragma('vm:notify-debugger-on-exception')
  void jumpToItem(int index) {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      animController.forward(from: 0);
      try {
        // ignore: invalid_use_of_visible_for_testing_member
        final offset = listController.getOffsetToReveal(index, 0.25);
        if (offset.isFinite) {
          if (nestedController case final nestedController?) {
            nestedController.nestedPositions.last.localJumpTo(offset);
          } else {
            scrollController.jumpTo(offset);
          }
        }
      } catch (_) {}
    });
  }

  @override
  Future<LoadingState> customGetData() => dialog != null
      ? ReplyGrpc.dialogList(
          type: replyType,
          oid: oid,
          root: rpid,
          dialog: dialog!,
          offset: paginationReply?.nextOffset,
        )
      : ReplyGrpc.detailList(
          type: replyType,
          oid: oid,
          root: rpid,
          rpid: id ?? 0,
          mode: mode,
          offset: paginationReply?.nextOffset,
        );

  @override
  Future<void> onReload() {
    if (loadingState.value.isSuccess) {
      index.value = null;
    }
    replyTree.value = null;
    showReplyTree.value = false;
    return super.onReload();
  }

  @override
  void onReply(
    ReplyInfo? replyItem, {
    int? oid,
    int? replyType,
    int? index,
  }) {
    assert(replyItem != null && index != null);

    final (bool inputDisable, String? hint) = replyHint;
    if (inputDisable) {
      return;
    }

    final oid = replyItem!.oid.toInt();
    final root = replyItem.id.toInt();
    final key = oid + root;

    Get.key.currentState!
        .push(
          PublishRoute(
            pageBuilder: (buildContext, animation, secondaryAnimation) {
              return ReplyPage(
                hint: hint,
                oid: oid,
                root: root,
                parent: root,
                replyType: this.replyType,
                replyItem: replyItem,
                items: savedReplies[key],
                onSave: (reply) {
                  if (reply.isEmpty) {
                    savedReplies.remove(key);
                  } else {
                    savedReplies[key] = reply.toList();
                  }
                },
              );
            },
          ),
        )
        .then((replyInfo) {
          if (replyInfo is ReplyInfo) {
            savedReplies.remove(key);

            count.value += 1;
            loadingState
              ..value.dataOrNull?.insert(index! + 1, replyInfo)
              ..refresh();
            if (replyTree.value case final tree?) {
              final treeIndex = treeIndexOfReply(replyItem);
              if (treeIndex != -1) {
                tree.appendLeaf(replyInfo, treeIndex);
                replyTree.refresh();
              }
            }
            if (enableCommAntifraud) {
              onCheckReply(replyInfo, isManual: false);
            }
          }
        });
  }

  @override
  void onClose() {
    _controller?.dispose();
    _controller = null;
    super.dispose();
  }
}
