#define DPDiaToolbar            "_TtC13NavigationBar17NavigationBarView"
#define DPDiaToolbarController  "_TtC13NavigationBar27NavigationBarViewController"
// The controller's lazily made back, forward and reload/stop controls (InteractiveIconControl<…>); nil until the bar first lays out.
#define DPDiaToolbarBackIvar    "$__lazy_storage_$_backButton"
#define DPDiaToolbarForwardIvar "$__lazy_storage_$_forwardButton"
#define DPDiaToolbarReloadIvar  "$__lazy_storage_$_reloadOrStopLoadingButton"
#define DPDiaCapsuleButton      "_TtC13NavigationBar26NavigationBarCapsuleButton"
#define DPDiaWebsitePermissionPopover "_TtC13NavigationBar31WebsitePermissionRequestPopover"
#define DPDiaBookmarksBar       "_TtC11BookmarkBar15BookmarkBarView"
#define DPDiaAddressField       "_TtC13NavigationBar16AssistantBarView"
#define DPDiaToggleControl      "_TtC13NavigationBar13ToggleControl"
#define DPDiaDestinationToggleTooltip "_TtC13NavigationBar45DestinationToggleTooltipContentViewController"
#define DPDiaLoadingIndicator   "_TtC13NavigationBar20LoadingIndicatorView"
#define DPDiaReloadIcon         "_TtC13NavigationBar14ReloadIconView"
#define DPDiaHoverTracker       "_TtC5ARCUI16ViewHoverTracker"
#define DPDiaHoverableButton    "_TtC5ARCUI15HoverableButton"
#define DPDiaHoverableControl   "_TtC5ARCUI16HoverableControl"
#define DPDiaSidebarHeader      "_TtC10TabSidebar17SidebarHeaderView"
#define DPDiaSidebarToggleIvar  "$__lazy_storage_$_sidebarToggleButton"  // The header's sidebar toggle, nil until made.
#define DPDiaSidebarCorner      "_TtC10TabSidebar17SidebarCornerView"
#define DPDiaTrafficLights      "_TtC5ARCUI21WindowStandardButtons"
#define DPDiaSidebarFooter      "_TtC10TabSidebar26SidebarContainerFooterView"
#define DPDiaFooterOverflow     "_TtC10TabSidebar24FooterOverflowButtonView"
#define DPDiaSidebarController  "_TtC10TabSidebar30SidebarContainerViewController"
#define DPDiaTabStripController "_TtC8TabStrip31TabStripContainerViewController"
#define DPDiaTabStrip           "_TtCC8TabStrip31TabStripContainerViewControllerP33_466228EC43BE4F33691D8E9BB7BFDE208RootView"
#define DPDiaTabStripTabs       "TabStrip.TabStripContainerView"
#define DPDiaSidebarRoot        "_TtC10TabSidebar15SidebarRootView"
#define DPDiaSidebarContainerRoot "_TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView"
#define DPDiaWindowBackground   "_TtGC5ARCUI25WindowFrameBackgroundViewC15WindowTreatment24WindowBackgroundBaseView_"
#define DPDiaWindow             "_TtC6Window14PlatformWindow"
#define DPDiaWindowController   "_TtC6Window24PlatformWindowController"
#define DPDiaLibraryButton      "_TtC10DiaLibrary17LibraryButtonView"
#define DPDiaLibraryCell        "_TtC10TabSidebar15LibraryCellView"
#define DPDiaPinnedExtension    "_TtC16PinnedExtensions19PinnedExtensionView"
#define DPDiaPinnedExtensionsView "_TtC16PinnedExtensions20PinnedExtensionsView"
#define DPDiaExtensionPopupWindow "_TtC4ADK230PlatformBrowserExtensionWindow"
#define DPDiaPinnedTab          "_TtC5TabUI15TabDockItemView"
#define DPDiaPinnedPeekTile     "_TtC5TabUI23TabDockItemPeekTileView"
#define DPDiaPinnedTabCard      "_TtC12TabPreviewUIP33_0170D9E3E5C7E28EB9CF80A3A0FFD69325TabHoverMenuPopoverWindow"
#define DPDiaTabPopoverVC       "_TtC5TabUI24TabPopoverViewController"
// The hover card's background (vibrancy in light, a solid fill in dark), and its window's root view controller's card chrome
// (ARCUI.PopoverBackgroundView: 12 pt corners, hairlines and shadow, 22 pt inside the window). Both are real from Objective-C.
#define DPDiaTabPopoverMaterial "_TtC5TabUIP33_DF90C98687C0C764C4DA74424665B38232TabPopoverMaterialBackgroundView"
#define DPDiaHoverCardChromeIvar "$__lazy_storage_$_containerView"
#define DPDiaPinnedTabOutline   "_TtC5TabUIP33_CFF5B89D7BC9743BBA6108D119E2E37020SelectionOutlineView"
#define DPDiaContentPane        "_TtC11ContentPane15ContentPaneView"
#define DPDiaContentContainer   "_TtC6Window20ContentContainerView"
#define DPDiaDropContainer      "_TtC15TabPresentation24TabPaneDropContainerView"
#define DPDiaFlippedView        "_TtC5ARCUI11FlippedView"
#define DPDiaWorkspacePlatter   "_TtC15TabPresentation20WorkspacePlatterView"
#define DPDiaPaneFrame          "_TtCC15TabPresentation27TabPaneLayoutViewController13PaneFrameView"
#define DPDiaPeekHostView       "_TtC15TabPresentation21WorkspacePeekHostView"
#define DPDiaPeekViewController "_TtC15TabPresentation27WorkspacePeekViewController"
// Dia 1.60 dropped the Workspace prefix; DPPeekHostViewName and DPPeekViewControllerName pick whichever this Dia has.
#define DPDiaPeekHostView160       "_TtC15TabPresentation12PeekHostView"
#define DPDiaPeekViewController160 "_TtC15TabPresentation18PeekViewController"
#define DPDiaSplitPane          "_TtC5ARCUI24SplitViewContentPaneView"
#define DPDiaFloatingSidebar    "_TtC6Window28FloatingSidebarContainerView"
#define DPDiaWindowBackgroundTile "_TtC15WindowTreatment24WindowBackgroundBaseView"
#define DPDiaNewTabPage         "NewTabPage.NewTabPageContentView"
#define DPDiaShadowView         "_TtC5ARCUI10ShadowView"
#define DPDiaWindowFrame       "_TtC6Window24PlatformWindowThemeFrame"
#define DPDiaWindowTint         "_TtC15WindowTreatment31WindowBackgroundOverlayTintView"
#define DPDiaColorView          "_TtC5ARCUI19BackgroundColorView"
#define DPDiaGradientView       "_TtC5ARCUI12GradientView"
#define DPDiaBrowser            "ArcBrowser"
#define DPDiaAppDelegate       "_TtC15BoostBrowserMac11AppDelegate"
#define DPDiaBrowserDelegate    "_TtC3ADK15ChromiumBrowser"
#define DPDiaWebContents        "ArcWebContents"
// The web contents' UI delegates, which Chromium tells about a page's security state (-webContents:didChangeVisibleSecurityState:).
#define DPDiaWebContentsUIDelegate "_TtC4ADK220WebContentController"
#define DPDiaTablessUIDelegate  "_TtC3ADK28TablessWebContentsUIDelegate"
#define DPDiaPageContentExtraction "ArcBrowserContextPageContentExtraction"
#define DPDiaAttachmentCell   "_TtC11Attachments18AttachmentCellView"
#define DPDiaAssistantSidebar   "_TtC6Window30AssistantSidebarViewController"
#define DPDiaAssistantSidebarLayout "_TtC6Window33AssistantSidebarLayoutCoordinator"
#define DPDiaNavigationController "ArcWebContentsNavigationController"
#define DPDiaMediaSession       "ArcWebContentsMediaSession"
#define DPDiaTabGroupProperties "ArcTabGroupProperties"
#define DPDiaTabSwitcher        "_TtC10RecentTabs26RecentTabsWindowController"
#define DPDiaTabSwitcherList    "_TtC10RecentTabs24RecentTabsViewController"
#define DPDiaSettingsController "_TtC11Preferences38SidebarPreferencesWindowViewController"
#define DPDiaSettingsWindow     "_TtC11Preferences25PlatformPreferencesWindow"
#define DPDiaProfilesTable      "_TtC11PreferencesP33_6E7E2AAA974892210E333FA6FCBB0CC017ProfilesTableView"
#define DPDiaSettingsHeader     "_TtC11Preferences25SettingsSectionHeaderView"
#define DPDiaSettingsSidebar    "_TtC11Preferences15SidebarListView"
#define DPDiaSpaceSwitcher      "_TtC10TabSidebar17SpaceSwitcherView"
#define DPDiaSpaceSwitcherItem  "_TtC10TabSidebar21SpaceSwitcherItemView"
#define DPDiaPageIndicatorDot   "_TtC8TabStripP33_B0CB782161153EFE9133A89C9E1DF5E27DotView"
#define DPDiaProfilePane        "_TtC11Preferences44DiaProfileDetailPreferencePaneViewController"
#define DPDiaSettingsFormGroup  "_TtC11Preferences21SettingsFormGroupView"
#define DPDiaThemePicker        "_TtC12ColorPalette15ThemePickerView"
#define DPDiaThemeOption        "_TtC12ColorPalette17ThemeOptionButton"
#define DPDiaAnchoredPanel      "_TtC16ThemeIntensityUI13AnchoredPanel"
#define DPDiaSettingsSidebarCell "_TtC11PreferencesP33_4E27E2219272DF78406B73092738280415SidebarCellView"
#define DPDiaPopover            "_TtCC14DynamicPopover28DynamicPopoverViewControllerP33_AB0357A1429F4D6D7F128058B713C93F8RootView"
#define DPDiaAssistantPanel     "_TtC20AssistantPanelUIBase22AssistantPanelRootView"
#define DPDiaChatHeader         "_TtC14AssistantPanel24AssistantPanelHeaderView"
#define DPDiaCommandBar         "_TtC15BoostCommandBar8RootView"
#define DPDiaCommandBarInput    "_TtC15BoostCommandBar18InputContainerView"
#define DPDiaCommandBarText     "_TtC15BoostCommandBar17TextContainerView"
#define DPDiaCommandBarIcon     "_TtC15BoostCommandBar17IconContainerView"
#define DPDiaCommandBarSuggestions "_TtC15BoostCommandBar15SuggestionsView"
#define DPDiaSuggestionCell     "_TtC15BoostCommandBar23SuggestionTableViewCell"
#define DPDiaSuggestionTitle    "_TtC15BoostCommandBar19SuggestionTitleView"
#define DPDiaSuggestionsTable   "_TtCC15BoostCommandBar15SuggestionsViewP33_086B7AAC03146EB344074D77152861FE9TableView"
#define DPDiaCommandBarToolbar  "_TtC15BoostCommandBar11ToolbarView"
#define DPDiaCommandBarButton   "_TtC15BoostCommandBar13ToolbarButton"
#define DPDiaTabView            "_TtC5TabUI7TabView"
#define DPDiaTabBackground      "TabUI.TabBackgroundView"
#define DPDiaTabContentView     "_TtC5TabUI14TabContentView"
#define DPDiaTabPageAttributes  "_TtC5TabUI33TabWebContentAttributesController"
#define DPDiaTabGroupCell       "_TtC5TabUI16TabGroupCellView"
#define DPDiaTabGroupView       "_TtC5TabUI12TabGroupView"
#define DPDiaTabGroupHeader     "_TtCC5TabUI12TabGroupViewP33_2D21A6DD71FA70F47D2A050BCF42293B10HeaderView"
#define DPDiaTabGroupBackground "_TtCC5TabUI16TabGroupCellViewP33_6B047B569AD47EBB5C3E7DC66393AFEF23ContainerBackgroundView"
#define DPDiaTabShape           "_TtC5TabUIP33_903BE4B7F5DFD8B21A7A465D1A9EF8E412TabShapeView"
#define DPDiaChatUsage          "_TtC15BoostCommandBar13ChatUsageView"
#define DPDiaStatusText         "_TtC10StatusText14StatusTextView"
#define DPDiaDownloadsMenu      "_TtC15DownloadsButton27DownloadsMenuViewController"
#define DPDiaReloadNudge        "_TtC13NavigationBar39AdBlockReloadNudgeContentViewController"
#define DPDiaDownloadsButton    "_TtC10TabSurface19DownloadsButtonView"
#define DPDiaTabSurfaceButton   "_TtC10TabSurface16TabSurfaceButton"
#define DPDiaCapabilityButton   "_TtC23AssistantCapabilitiesUI36AssistantCapabilitiesToolbarItemView"
#define DPDiaPersonalizeButton  "_TtC22AssistantPersonalityUI17PersonalizeButton"
#define DPDiaTrialButton        "_TtC13NavigationBar24AdvancedChatUpsellButton"
#define DPDiaDefaultBrowserBanner "_TtC14DefaultBrowser24DefaultBrowserUpsellView"
#define DPDiaNewTabLogo         "_TtC15Personalization13DiaIconButton"
#define DPDiaNewTabLogoParticles "_TtC7PowerUp16LogoParticleView"
#define DPDiaNewTabLogoView     "NewTabPage.LogoView"
#define DPDiaSkillsSuggestions  "_TtC17SkillsSuggestions21SkillsSuggestionsView"
#define DPDiaNewTabButton       "_TtC7TabList14NewTabCellView"
#define DPDiaBrowserContext     "ArcBrowserContext"
#define DPDiaAppConfiguration   "ArcBrowserApplicationConfiguration"
#define DPDiaRenderWidget       "RenderWidgetHostViewCocoa"
#define DPDiaWebContentsConfiguration "ArcWebContentsConfiguration"
#define DPDiaWebContent         "_TtC3ADK18WebContentChromium"  // A Swift class: look it up after launch.
#define DPDiaTabList            "_TtC7TabList11TabListView"
#define DPDiaTabListSeparator   "_TtC7TabList20TabListSeparatorView"
#define DPDiaTabListCollection  "_TtCC7TabList11TabListView14CollectionView"
#define DPDiaFeatheredLabel     "_TtC5ARCUI24FeatheredTruncatingLabel"
#define DPDiaTabListHeader      "_TtC7TabList24TabListSectionHeaderView"  // "Pinned", "Today": its titleLabel is the section look.
#define DPDiaTransitioningLabel "_TtC5ARCUI27FeatheredTransitioningLabel"
#define DPDiaTabListLayout      "_TtC7TabList27TabListCollectionViewLayout"
#define DPDiaSpacePagingScroll  "_TtC7TabListP33_9A67AB465A78F9E1122D59704CA866E621SpacePagingScrollView"
#define DPDiaPagingViewport     "_TtC10TabSidebarP33_4A67FA3C8324F2ECAC6E1F157A3ED50018PagingViewportView"
#define DPDiaProfileIndicatorWrapper "_TtC10TabSidebarP33_A5F3A8A897E2A4EF3CD6E432ADFF7F2727ProfileIndicatorWrapperView"
#define DPDiaProfileIndicatorButton "_TtC10TabSidebar29SidebarProfileIndicatorButton"
#define DPDiaProfileIndicatorTitle "_TtC16ProfileIndicator25ProfileIndicatorTitleView"
#define DPDiaDialogPanel        "_TtC6Dialog15DialogPanelView"
#define DPDiaDialogButton       "_TtC6Dialog12DialogButton"
#define DPDiaDialogPanelVC      "_TtC6Dialog25DialogPanelViewController"
#define DPDiaDialogPanelWC      "_TtC6Dialog27DialogPanelWindowController"
#define DPDiaAppsUpsellBar      "_TtC13AppsUpsellBar17AppsUpsellBarView"

// Dia's ArcWebContentsNavigationDisposition, numbered differently from Chromium's.
enum { DPIgnoreAction = 0, DPCurrentTab = 1, DPForegroundTab = 2, DPBackgroundTab = 3, DPNewWindow = 5, DPPopup = 6, DPSplitView = 9, DPPeekDisposition = 11 };

// Dia's Swift stored properties, read or written in place. Swift gives its ivars an empty type encoding, so a slot is used only when
// the encoding is that (or an Objective-C one at least `size` long, as tests declare) and the ivar has `size` bytes before the next
// one. Anything else (a renamed or retyped property) gives NULL, never a slot that would spill into its neighbour.
#include <malloc/malloc.h>
static inline void *DPDiaIvarTyped(id object, const char *name, size_t size, const char **type) {
    for (Class cls = object && name ? object_getClass(object) : Nil; cls; cls = class_getSuperclass(cls)) {
        unsigned count = 0;
        Ivar *ivars = class_copyIvarList(cls, &count), found = NULL;
        for (unsigned i = 0; i < count && !found; i++) if (!strcmp(ivar_getName(ivars[i]) ?: "", name)) found = ivars[i];
        ptrdiff_t offset = found ? ivar_getOffset(found) : 0, end = (ptrdiff_t)class_getInstanceSize(cls);
        for (unsigned i = 0; found && i < count; i++)
            if (ivar_getOffset(ivars[i]) > offset && ivar_getOffset(ivars[i]) < end) end = ivar_getOffset(ivars[i]);
        free(ivars);
        if (!found) continue;
        const char *encoding = ivar_getTypeEncoding(found) ?: "";
        NSUInteger declared = SIZE_MAX;
        @try { if (*encoding) NSGetSizeAndAlignment(encoding, &declared, NULL); } @catch (NSException *e) { declared = 0; }
        if (type) *type = encoding;
        return end - offset >= (ptrdiff_t)size && declared >= size ? (uint8_t *)(__bridge void *)object + offset : NULL;
    }
    return NULL;
}
static inline void *DPDiaIvar(id object, const char *name, size_t size) { return DPDiaIvarTyped(object, name, size, NULL); }
// An object Dia keeps in a stored property: pointer-sized, an object encoding (or Swift's empty one) and a heap object; else nil.
static inline id DPDiaObject(id object, const char *name) {
    const char *type = NULL;
    void **slot = DPDiaIvarTyped(object, name, sizeof(void *), &type);
    if (!slot || ((uintptr_t)slot % sizeof(void *)) || (*type && *type != '@') || !*slot) return nil;
    return malloc_zone_from_ptr(*slot) ? (__bridge id)*slot : nil;
}
