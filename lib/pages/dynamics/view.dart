import 'package:PiliPlus/common/widgets/scroll_physics.dart';
import 'package:PiliPlus/common/widgets/apple_dock_motion.dart';
import 'package:PiliPlus/common/widgets/ios_glass_surface.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/dynamic/dynamics_type.dart';
import 'package:PiliPlus/models/common/dynamic/up_panel_position.dart';
import 'package:PiliPlus/models/dynamics/up.dart';
import 'package:PiliPlus/pages/common/common_page.dart';
import 'package:PiliPlus/pages/dynamics/controller.dart';
import 'package:PiliPlus/pages/dynamics/widgets/up_panel.dart';
import 'package:PiliPlus/pages/dynamics_create/view.dart';
import 'package:PiliPlus/pages/dynamics_tab/view.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/utils/extension/context_ext.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:flutter/material.dart' hide DraggableScrollableSheet;
import 'package:get/get.dart';

class DynamicsPage extends StatefulWidget {
  const DynamicsPage({super.key});

  @override
  State<DynamicsPage> createState() => _DynamicsPageState();
}

class _DynamicsPageState extends CommonPageState<DynamicsPage>
    with AutomaticKeepAliveClientMixin {
  final _dynamicsController = Get.putOrFind(DynamicsController.new);
  UpPanelPosition get upPanelPosition => _dynamicsController.upPanelPosition;
  late final MainController _mainController = Get.find<MainController>();
  bool _dockVisible = true;

  bool _onDockScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    var visible = _dockVisible;
    if (notification.metrics.pixels <=
        notification.metrics.minScrollExtent + 20) {
      visible = true;
    } else if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0;
      if (delta > 0) {
        visible = false;
      } else if (delta < 0) {
        visible = true;
      }
    }
    if (visible != _dockVisible) {
      setState(() => _dockVisible = visible);
    }
    return false;
  }

  @override
  bool get wantKeepAlive => true;

  Widget _createDynamicBtn(ThemeData theme, {bool isRight = true}) => Center(
    child: Container(
      width: 34,
      height: 34,
      margin: EdgeInsets.only(left: !isRight ? 16 : 0, right: isRight ? 16 : 0),
      child: IconButton(
        tooltip: '发布动态',
        style: ButtonStyle(
          padding: const WidgetStatePropertyAll(EdgeInsets.zero),
          backgroundColor: WidgetStatePropertyAll(
            theme.colorScheme.secondaryContainer,
          ),
        ),
        onPressed: () => CreateDynPanel.onCreateDyn(context),
        icon: Icon(
          Icons.add,
          size: 18,
          color: theme.colorScheme.onSecondaryContainer,
        ),
      ),
    ),
  );

  Widget upPanelPart(ThemeData theme) {
    final isTop = upPanelPosition == .top;
    final needBg = upPanelPosition.index > 2;
    return Material(
      type: needBg ? .canvas : .transparency,
      color: needBg ? theme.colorScheme.surface : null,
      child: SizedBox(
        width: isTop ? null : 64,
        height: isTop ? 76 : null,
        child: NotificationListener<ScrollEndNotification>(
          onNotification: (notification) {
            final metrics = notification.metrics;
            if (metrics.pixels >= metrics.maxScrollExtent - 300) {
              _dynamicsController.onLoadMore();
            }
            return false;
          },
          child: Obx(
            () => _buildUpPanel(_dynamicsController.loadingState.value),
          ),
        ),
      ),
    );
  }

  Widget _glassUpPanel(
    BuildContext context,
    ThemeData theme, {
    required bool left,
  }) {
    final shortestSide = MediaQuery.sizeOf(context).shortestSide;
    final dockScale = shortestSide >= 600
        ? (1.12 * shortestSide / 744).clamp(1.08, 1.24).toDouble()
        : (shortestSide / 390).clamp(0.92, 1.10).toDouble();
    // FloatingNavigationBar occupies 64*dockScale plus 8*dockScale bottom
    // padding; extendBody=true lets the body run behind it. Reserve the same
    // height (plus an 8px gap) so the glass side dock cannot overlap it.
    final bottomClearance =
        (64 + 8) * dockScale + MediaQuery.viewPaddingOf(context).bottom + 8;
    return Padding(
      padding: left
          ? EdgeInsets.fromLTRB(8, 8, 4, bottomClearance)
          : EdgeInsets.fromLTRB(4, 8, 8, bottomClearance),
      child: AppleGlassSurface(
        borderRadius: 26,
        style: IOSGlassStyle.clear,
        tintColor: const Color(0x16000000),
        materialOpacity: 1,
        child: upPanelPart(theme),
      ),
    );
  }

  Widget _buildUpPanel(LoadingState<FollowUpModel> upState) {
    return switch (upState) {
      Loading() => const SizedBox.shrink(),
      Success(:final response) => UpPanel(
        upData: response,
        dynamicsController: _dynamicsController,
      ),
      Error() => Center(
        child: IconButton(
          icon: const Icon(Icons.refresh),
          onPressed: _dynamicsController.onReload,
        ),
      ),
    };
  }

  bool get checkPage =>
      _mainController.navigationBars[0] != .dynamics &&
      _mainController.selectedIndex.value == 0;

  @override
  bool onNotificationType1(UserScrollNotification notification) {
    if (checkPage) {
      return false;
    }
    return super.onNotificationType1(notification);
  }

  @override
  bool onNotificationType2(ScrollNotification notification) {
    if (checkPage) {
      return false;
    }
    return super.onNotificationType2(notification);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);

    Widget? drawer;
    Widget? endDrawer;

    Widget? leading;
    List<Widget>? actions;

    Widget child = tabBarView(
      controller: _dynamicsController.tabController,
      children: DynamicsTabType.values
          .map((e) => DynamicsTabPage(dynamicsType: e))
          .toList(),
    );

    final useDockSideRail =
        IOSGlassSurface.isSupported &&
        context.isTablet &&
        _mainController.optTabletNav;
    if (useDockSideRail) {
      // The tablet dock already owns the following-UP panel.
      actions = [_createDynamicBtn(theme)];
    } else {
      switch (upPanelPosition) {
        case UpPanelPosition.top:
          child = Column(
            children: [
              upPanelPart(theme),
              Expanded(child: child),
            ],
          );
          actions = [_createDynamicBtn(theme)];
        case UpPanelPosition.leftFixed:
          child = Row(
            children: [
              _glassUpPanel(context, theme, left: true),
              Expanded(child: child),
            ],
          );
          actions = [_createDynamicBtn(theme)];
        case UpPanelPosition.rightFixed:
          child = Row(
            children: [
              Expanded(child: child),
              _glassUpPanel(context, theme, left: false),
            ],
          );
          actions = [_createDynamicBtn(theme)];
        case UpPanelPosition.leftDrawer:
          drawer = upPanelPart(theme);
          actions = [_createDynamicBtn(theme)];
        case UpPanelPosition.rightDrawer:
          endDrawer = upPanelPart(theme);
          leading = _createDynamicBtn(theme, isRight: false);
      }
    }

    final appBar = AppBar(
      primary: false,
      leading: leading,
      leadingWidth: 50,
      toolbarHeight: 50,
      backgroundColor: Colors.transparent,
      title: AppleDockMotion(
        onSwipe: (direction) {
          final controller = _dynamicsController.tabController;
          final next = (controller.index + direction).clamp(
            0,
            DynamicsTabType.values.length - 1,
          );
          if (next != controller.index) controller.animateTo(next);
        },
        child: SizedBox(
          height: 50,
          child: TabBar(
            dividerHeight: 0,
            isScrollable: true,
            tabAlignment: IOSGlassSurface.isSupported
                ? TabAlignment.start
                : TabAlignment.center,
            dividerColor: Colors.transparent,
            labelColor: theme.colorScheme.primary,
            indicatorColor: theme.colorScheme.primary,
            controller: _dynamicsController.tabController,
            unselectedLabelColor: theme.colorScheme.onSurface,
            labelStyle:
                TabBarTheme.of(context).labelStyle?.copyWith(fontSize: 13) ??
                const TextStyle(fontSize: 13),
            tabs: DynamicsTabType.values
                .map(
                  (e) => Tab(
                    child: AppleDockMotionItem(child: Text(e.label)),
                  ),
                )
                .toList(),
            onTap: (index) {
              if (!_dynamicsController.tabController.indexIsChanging) {
                _dynamicsController.animateToTop();
              }
            },
          ),
        ),
      ),
      actions: actions,
    );
    final PreferredSizeWidget effectiveAppBar = IOSGlassSurface.isSupported
        ? PreferredSize(
            preferredSize: const Size.fromHeight(58),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
              child: Align(
                alignment: Alignment.centerRight,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: IOSGlassSurface(
                    borderRadius: 25,
                    tintColor: const Color(0x16000000),
                    style: IOSGlassStyle.regular,
                    child: appBar,
                  ),
                ),
              ),
            ),
          )
        : appBar;
    final PreferredSizeWidget topBar = IOSGlassSurface.isSupported
        ? PreferredSize(
            preferredSize: effectiveAppBar.preferredSize,
            child: AnimatedSlide(
              offset: _dockVisible ? Offset.zero : const Offset(0, -0.25),
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              child: AnimatedOpacity(
                opacity: _dockVisible ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                child: IgnorePointer(
                  ignoring: !_dockVisible,
                  child: effectiveAppBar,
                ),
              ),
            ),
          )
        : effectiveAppBar;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.transparent,
      appBar: topBar,
      drawer: drawer,
      endDrawer: endDrawer,
      body: NotificationListener<ScrollNotification>(
        onNotification: _onDockScroll,
        child: onBuild(child),
      ),
    );
  }
}
