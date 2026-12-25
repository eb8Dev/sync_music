import 'package:flutter/material.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/kit.dart';

/// The frame around the quiet screens: back, big title, list, one action.
class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.title, this.children = const [], this.sliver, this.actions = const [], this.footer});
  final String title;
  final List<Widget> children, actions;
  final Widget? sliver, footer;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  children: [
                    RoundButton(Icons.arrow_back_rounded, label: 'Back', onTap: () => Navigator.maybePop(context)),
                    const Spacer(),
                    ...actions,
                  ],
                ),
              ),
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
                        child: Semantics(header: true, child: Text(title, style: T.display(40, width: 118))),
                      ),
                    ),
                    sliver ?? SliverList.list(children: children),
                    const SliverToBoxAdapter(child: SizedBox(height: 32)),
                  ],
                ),
              ),
              if (footer != null) Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 16), child: footer),
            ],
          ),
        ),
      ),
    ),
  );
}
