import 'package:dajov/app/navigation/app_destination.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum LibrarySection { albums, favorites, dedications }

@immutable
class NavigationState {
  const NavigationState({
    this.destination = AppDestination.home,
    this.isSidebarCompact = false,
    this.isPlayerExpanded = false,
    this.isNowPlayingPanelOpen = true,
    this.isLyricsOpen = false,
    this.focusedLibrarySection,
    this.librarySectionFocusTick = 0,
  });

  final AppDestination destination;
  final bool isSidebarCompact;
  final bool isPlayerExpanded;
  final bool isNowPlayingPanelOpen;
  final bool isLyricsOpen;
  final LibrarySection? focusedLibrarySection;
  final int librarySectionFocusTick;

  NavigationState copyWith({
    AppDestination? destination,
    bool? isSidebarCompact,
    bool? isPlayerExpanded,
    bool? isNowPlayingPanelOpen,
    bool? isLyricsOpen,
    LibrarySection? focusedLibrarySection,
    int? librarySectionFocusTick,
  }) {
    return NavigationState(
      destination: destination ?? this.destination,
      isSidebarCompact: isSidebarCompact ?? this.isSidebarCompact,
      isPlayerExpanded: isPlayerExpanded ?? this.isPlayerExpanded,
      isNowPlayingPanelOpen:
          isNowPlayingPanelOpen ?? this.isNowPlayingPanelOpen,
      isLyricsOpen: isLyricsOpen ?? this.isLyricsOpen,
      focusedLibrarySection:
          focusedLibrarySection ?? this.focusedLibrarySection,
      librarySectionFocusTick:
          librarySectionFocusTick ?? this.librarySectionFocusTick,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NavigationState &&
        other.destination == destination &&
        other.isSidebarCompact == isSidebarCompact &&
        other.isPlayerExpanded == isPlayerExpanded &&
        other.isNowPlayingPanelOpen == isNowPlayingPanelOpen &&
        other.isLyricsOpen == isLyricsOpen &&
        other.focusedLibrarySection == focusedLibrarySection &&
        other.librarySectionFocusTick == librarySectionFocusTick;
  }

  @override
  int get hashCode => Object.hash(
        destination,
        isSidebarCompact,
        isPlayerExpanded,
        isNowPlayingPanelOpen,
        isLyricsOpen,
        focusedLibrarySection,
        librarySectionFocusTick,
      );
}

class NavigationNotifier extends Notifier<NavigationState> {
  @override
  NavigationState build() => const NavigationState();

  void setDestination(AppDestination destination) {
    state = state.copyWith(
      destination: destination,
      isPlayerExpanded: false,
    );
  }

  void openLibrarySection(LibrarySection section) {
    state = state.copyWith(
      destination: AppDestination.library,
      isPlayerExpanded: false,
      focusedLibrarySection: section,
      librarySectionFocusTick: state.librarySectionFocusTick + 1,
    );
  }

  void toggleSidebarCompact() {
    state = state.copyWith(isSidebarCompact: !state.isSidebarCompact);
  }

  void setPlayerExpanded(bool expanded) {
    if (state.isPlayerExpanded == expanded) return;
    state = state.copyWith(isPlayerExpanded: expanded);
  }

  void togglePlayerExpanded() {
    state = state.copyWith(isPlayerExpanded: !state.isPlayerExpanded);
  }

  void toggleNowPlayingPanel() {
    state = state.copyWith(
      isNowPlayingPanelOpen: !state.isNowPlayingPanelOpen,
    );
  }

  void toggleLyrics() {
    state = state.copyWith(isLyricsOpen: !state.isLyricsOpen);
  }

  void openPlayerWithLyrics() {
    state = state.copyWith(
      isPlayerExpanded: true,
      isLyricsOpen: true,
    );
  }
}

final NotifierProvider<NavigationNotifier, NavigationState> navigationProvider =
    NotifierProvider<NavigationNotifier, NavigationState>(
  NavigationNotifier.new,
);
