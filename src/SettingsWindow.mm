#import "YavqoTheme.h"
#import "SettingsWindow.h"
#import "SaturnImporter.h"
#import "Settings.h"
#import "SaturnDefaultBrowser.h"
#import "SaturnAppDelegate.h"
#import "SaturnShield.h"

// Settings: search, home and new tabs, downloads, privacy, default browser, import and reset.
// The cards scroll when the window is shorter than the content (most laptops).

static const CGFloat kW = 560, kH = 800, kPad = 28, kCardPad = 22;

// Cards are flipped so rows can be laid out top-down, which reads the same as the design.
@interface YSettingsDocView : NSView @end
@implementation YSettingsDocView
- (BOOL)isFlipped { return YES; }
@end

static NSView *SettingsCard(void) {
    YSettingsDocView *v = [[YSettingsDocView alloc] initWithFrame:NSZeroRect];
    v.wantsLayer = YES;
    v.layer.cornerRadius = 24;
    v.layer.backgroundColor = Y_soft().CGColor;
    return v;
}
static NSTextField *SettingsLabel(NSString *text, CGFloat size, NSFontWeight weight, NSColor *color) {
    NSTextField *l = [NSTextField labelWithString:text];
    l.font = [NSFont systemFontOfSize:size weight:weight];
    l.textColor = color;
    return l;
}
// A white, hairline-bordered field well, matching the search-field style in the rest of the app.
static NSView *SettingsFieldBox(NSTextField *field) {
    NSView *box = [[NSView alloc] initWithFrame:NSZeroRect];
    box.wantsLayer = YES;
    box.layer.cornerRadius = 12;
    box.layer.backgroundColor = [NSColor whiteColor].CGColor;
    box.layer.borderColor = Y_border().CGColor;
    box.layer.borderWidth = 1;
    [box addSubview:field];
    return box;
}
static NSTextField *SettingsField(NSString *placeholder) {
    NSTextField *f = [[NSTextField alloc] initWithFrame:NSZeroRect];
    f.bezeled = NO;
    f.drawsBackground = NO;
    f.focusRingType = NSFocusRingTypeNone;
    f.font = [NSFont systemFontOfSize:13];
    f.textColor = Y_ink();
    f.placeholderAttributedString = [[NSAttributedString alloc] initWithString:placeholder attributes:@{NSForegroundColorAttributeName: Y_muted2(), NSFontAttributeName: [NSFont systemFontOfSize:13]}];
    return f;
}
static NSSwitch *SettingsSwitch(BOOL on, id target, SEL action) {
    NSSwitch *s = [[NSSwitch alloc] initWithFrame:NSMakeRect(0, 0, 38, 22)];
    s.state = on ? NSControlStateValueOn : NSControlStateValueOff;
    s.target = target;
    s.action = action;
    return s;
}

@interface SettingsWindow () <NSTextFieldDelegate>
@property (nonatomic, strong) NSView *doc;
@property (nonatomic, strong) NSView *engineCard, *homeCard, *downloadsCard, *privacyCard, *browserCard, *importCard, *resetCard;
@property (nonatomic, strong) NSTextField *importTitle, *importDesc;
@property (nonatomic, strong) NSButton *importButton;
@property (nonatomic, strong) NSTextField *engineTitle, *engineDesc, *previewLabel, *errorLabel;
@property (nonatomic, strong) NSPopUpButton *enginePopup;
@property (nonatomic, strong) NSView *customBox;
@property (nonatomic, strong) NSTextField *customField;
@property (nonatomic, strong) NSTextField *homeTitle, *homeDesc, *tabKindLabel, *downloadTitle, *downloadDesc, *downloadPathLabel;
@property (nonatomic, strong) NSView *homepageBox;
@property (nonatomic, strong) NSTextField *homepageField;
@property (nonatomic, strong) NSPopUpButton *tabKindPopup;
@property (nonatomic, strong) NSButton *chooseFolderButton;
@property (nonatomic, strong) NSTextField *privacyTitle, *privacyDesc;
@property (nonatomic, strong) NSArray<NSTextField *> *privacyRows;
@property (nonatomic, strong) NSSwitch *shieldSwitch, *cookieSwitch, *popupSwitch, *suggestSwitch;
@property (nonatomic, strong) NSTextField *browserTitle, *browserStatus;
@property (nonatomic, strong) NSImageView *browserIcon;
@property (nonatomic, strong) NSButton *browserButton;
@property (nonatomic, strong) NSTextField *resetTitle, *resetDesc, *versionLabel;
@property (nonatomic, strong) NSButton *resetButton, *doneButton;
@end

@implementation SettingsWindow

+ (instancetype)shared {
    static SettingsWindow *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [[SettingsWindow alloc] initWithSettingsUI]; });
    return s;
}

- (instancetype)initWithSettingsUI {
    self = [super initWithContentRect:NSMakeRect(0, 0, kW, kH) styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable) backing:NSBackingStoreBuffered defer:NO];
    if (self) {
        self.title = @"Settings";
        self.releasedWhenClosed = NO;
        self.backgroundColor = [NSColor whiteColor];
        self.appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua];
        [self buildUI];
        [self loadCurrent];
    }
    return self;
}

#pragma mark Build

- (void)buildUI {
    NSView *c = self.contentView;
    c.wantsLayer = YES;
    c.layer.backgroundColor = [NSColor whiteColor].CGColor;

    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:c.bounds];
    scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    scroll.drawsBackground = NO;
    scroll.hasVerticalScroller = YES;
    scroll.autohidesScrollers = YES;
    scroll.scrollerStyle = NSScrollerStyleOverlay;
    _doc = [[YSettingsDocView alloc] initWithFrame:NSMakeRect(0, 0, kW, 1200)];
    scroll.documentView = _doc;
    [c addSubview:scroll];

    // --- Search engine
    _engineCard = SettingsCard();
    _engineTitle = SettingsLabel(@"Search engine", 17, NSFontWeightMedium, Y_ink());
    _engineDesc = SettingsLabel(@"Used when you type a search in the address bar.", 13, NSFontWeightRegular, Y_muted());
    _enginePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    for (SaturnSearchEngineInfo *info in SaturnSearchEngineInfo.allEngines) {
        [_enginePopup addItemWithTitle:info.name];
        NSMenuItem *item = [_enginePopup itemWithTitle:info.name];
        if (info.iconSymbol.length) {
            NSImage *img = [NSImage imageWithSystemSymbolName:info.iconSymbol accessibilityDescription:nil];
            if (img) { img.size = NSMakeSize(14, 14); item.image = img; }
        }
    }
    _enginePopup.target = self;
    _enginePopup.action = @selector(engineChanged:);
    _enginePopup.font = [NSFont systemFontOfSize:14];

    _customField = SettingsField(@"https://example.com/search?q=%s");
    _customField.delegate = self;
    _customBox = SettingsFieldBox(_customField);

    _errorLabel = SettingsLabel(@"", 12, NSFontWeightRegular, Y_negative());
    _previewLabel = SettingsLabel(@"", 12, NSFontWeightRegular, Y_muted());
    _previewLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    for (NSView *v in @[_engineTitle, _engineDesc, _enginePopup, _customBox, _errorLabel, _previewLabel]) [_engineCard addSubview:v];
    [_doc addSubview:_engineCard];

    // --- Home and new tabs
    _homeCard = SettingsCard();
    _homeTitle = SettingsLabel(@"Home and new tabs", 17, NSFontWeightMedium, Y_ink());
    _homeDesc = SettingsLabel(@"The page ⌘T and the Home button open.", 13, NSFontWeightRegular, Y_muted());
    _homepageField = SettingsField(@"Leave empty to use your search engine's home");
    _homepageField.delegate = self;
    _homepageBox = SettingsFieldBox(_homepageField);
    _tabKindLabel = SettingsLabel(@"New tabs open", 13, NSFontWeightRegular, Y_ink());
    _tabKindPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [_tabKindPopup addItemWithTitle:@"Your home page"];
    [_tabKindPopup addItemWithTitle:@"A blank page"];
    _tabKindPopup.target = self;
    _tabKindPopup.action = @selector(newTabChanged:);
    _tabKindPopup.font = [NSFont systemFontOfSize:13];
    for (NSView *v in @[_homeTitle, _homeDesc, _homepageBox, _tabKindLabel, _tabKindPopup]) [_homeCard addSubview:v];
    [_doc addSubview:_homeCard];

    // --- Downloads
    _downloadsCard = SettingsCard();
    _downloadTitle = SettingsLabel(@"Downloads", 17, NSFontWeightMedium, Y_ink());
    _downloadDesc = SettingsLabel(@"Where Saturn saves the files you download.", 13, NSFontWeightRegular, Y_muted());
    _downloadPathLabel = SettingsLabel(@"", 13, NSFontWeightRegular, Y_ink());
    _downloadPathLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    _chooseFolderButton = [NSButton buttonWithTitle:@"Choose…" target:self action:@selector(chooseDownloadFolder:)];
    _chooseFolderButton.bezelStyle = NSBezelStyleRounded;
    _chooseFolderButton.frame = NSMakeRect(0, 0, 100, 32);
    YT_pill(_chooseFolderButton, NO);
    for (NSView *v in @[_downloadTitle, _downloadDesc, _downloadPathLabel, _chooseFolderButton]) [_downloadsCard addSubview:v];
    [_doc addSubview:_downloadsCard];

    // --- Privacy
    _privacyCard = SettingsCard();
    _privacyTitle = SettingsLabel(@"Privacy", 17, NSFontWeightMedium, Y_ink());
    _privacyDesc = SettingsLabel(@"Saturn Shield blocks ads, trackers and mining scripts.", 13, NSFontWeightRegular, Y_muted());
    SaturnShield *shield = [SaturnShield shared];
    _shieldSwitch = SettingsSwitch(shield.isShieldGloballyEnabled, self, @selector(privacyChanged:));
    _cookieSwitch = SettingsSwitch(shield.blockCookieNotices, self, @selector(privacyChanged:));
    _popupSwitch = SettingsSwitch(shield.blockPopups, self, @selector(privacyChanged:));
    _suggestSwitch = SettingsSwitch(SaturnSettings.shared.searchSuggestionsEnabled, self, @selector(privacyChanged:));
    NSArray<NSString *> *rowTitles = @[@"Block ads, trackers and miners", @"Hide cookie notices", @"Block pop-ups", @"Show suggestions while typing"];
    NSMutableArray<NSTextField *> *rowLabels = [NSMutableArray array];
    for (NSString *t in rowTitles) {
        NSTextField *l = SettingsLabel(t, 13, NSFontWeightRegular, Y_ink());
        [rowLabels addObject:l];
        [_privacyCard addSubview:l];
    }
    _privacyRows = rowLabels;
    for (NSView *v in @[_privacyTitle, _privacyDesc, _shieldSwitch, _cookieSwitch, _popupSwitch, _suggestSwitch]) [_privacyCard addSubview:v];
    [_doc addSubview:_privacyCard];

    // --- Default browser
    _browserCard = SettingsCard();
    _browserIcon = [[NSImageView alloc] initWithFrame:NSZeroRect];
    _browserIcon.contentTintColor = Y_blue();
    _browserTitle = SettingsLabel(@"Default browser", 17, NSFontWeightMedium, Y_ink());
    _browserStatus = SettingsLabel(@"", 13, NSFontWeightRegular, Y_muted());
    _browserButton = [NSButton buttonWithTitle:@"Make default" target:self action:@selector(makeDefaultBrowser:)];
    _browserButton.bezelStyle = NSBezelStyleRounded;
    _browserButton.frame = NSMakeRect(0, 0, 140, 40);
    YT_pill(_browserButton, YES);
    for (NSView *v in @[_browserIcon, _browserTitle, _browserStatus, _browserButton]) [_browserCard addSubview:v];
    [_doc addSubview:_browserCard];

    // --- Import
    _importCard = SettingsCard();
    _importTitle = SettingsLabel(@"Import from another browser", 17, NSFontWeightMedium, Y_ink());
    _importDesc = SettingsLabel(@"Bring in bookmarks and history from Chrome, Safari, Firefox and others.", 13, NSFontWeightRegular, Y_muted());
    _importButton = [NSButton buttonWithTitle:@"Import…" target:self action:@selector(importFromBrowser:)];
    _importButton.bezelStyle = NSBezelStyleRounded;
    _importButton.frame = NSMakeRect(0, 0, 140, 40);
    YT_pill(_importButton, NO);
    for (NSView *v in @[_importTitle, _importDesc, _importButton]) [_importCard addSubview:v];
    [_doc addSubview:_importCard];

    // --- Reset
    _resetCard = SettingsCard();
    _resetTitle = SettingsLabel(@"Reset Saturn", 17, NSFontWeightMedium, Y_ink());
    _resetDesc = [NSTextField wrappingLabelWithString:@"Clears your history, bookmarks, cookies and site data, saved settings and your sign-in, then starts setup again. Files you downloaded are kept."];
    _resetDesc.font = [NSFont systemFontOfSize:13];
    _resetDesc.textColor = Y_muted();
    _resetButton = [[NSButton alloc] initWithFrame:NSZeroRect];
    _resetButton.bordered = NO;
    _resetButton.wantsLayer = YES;
    _resetButton.layer.cornerRadius = 22;
    _resetButton.layer.backgroundColor = [NSColor whiteColor].CGColor;
    _resetButton.layer.borderColor = Y_negative().CGColor;
    _resetButton.layer.borderWidth = 2;
    NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
    ps.alignment = NSTextAlignmentCenter;
    _resetButton.attributedTitle = [[NSAttributedString alloc] initWithString:@"Reset Saturn…" attributes:@{NSForegroundColorAttributeName: Y_negative(), NSFontAttributeName: [NSFont systemFontOfSize:14 weight:NSFontWeightBold], NSParagraphStyleAttributeName: ps}];
    _resetButton.target = self;
    _resetButton.action = @selector(resetTapped:);
    for (NSView *v in @[_resetTitle, _resetDesc, _resetButton]) [_resetCard addSubview:v];
    [_doc addSubview:_resetCard];

    // --- Footer stays fixed under the scrolling cards
    NSView *footer = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, kW, 60)];
    footer.wantsLayer = YES;
    footer.layer.backgroundColor = [NSColor whiteColor].CGColor;
    footer.autoresizingMask = NSViewWidthSizable | NSViewMaxYMargin;
    [c addSubview:footer];
    NSString *ver = [NSBundle mainBundle].infoDictionary[@"CFBundleShortVersionString"] ?: @"";
    _versionLabel = SettingsLabel([NSString stringWithFormat:@"Saturn %@", ver], 12, NSFontWeightRegular, Y_muted());
    [c addSubview:_versionLabel];
    _doneButton = [NSButton buttonWithTitle:@"Done" target:self action:@selector(close:)];
    _doneButton.bezelStyle = NSBezelStyleRounded;
    _doneButton.frame = NSMakeRect(0, 0, 120, 40);
    YT_pill(_doneButton, YES);
    _doneButton.keyEquivalent = @"\r";
    [c addSubview:_doneButton];

    // The macOS confirmation dialog takes focus away; refresh when we get it back
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshDefaultBrowserRow) name:NSWindowDidBecomeKeyNotification object:self];
    [self relayout];
}

// Cards stack top-down; the search and home cards grow when "Custom" is chosen or an error is showing.
- (void)relayout {
    const CGFloat cw = kW - 2 * kPad, inner = cw - 2 * kCardPad;
    BOOL custom = !_customBox.hidden, err = _errorLabel.stringValue.length > 0;

    CGFloat y = 28;
    NSTextField *title = [_doc viewWithTag:900];
    if (!title) {
        title = SettingsLabel(@"Settings", 28, NSFontWeightMedium, Y_ink());
        title.tag = 900;
        [_doc addSubview:title];
    }
    title.frame = NSMakeRect(kPad, y, cw, 36);
    y += 36 + 22;

    // Search engine card
    CGFloat h = kCardPad + 22 + 4 + 18 + 14 + 32 + (custom ? 10 + 40 : 0) + (err ? 8 + 16 : 0) + 12 + 16 + kCardPad;
    _engineCard.frame = NSMakeRect(kPad, y, cw, h);
    CGFloat iy = kCardPad;
    _engineTitle.frame = NSMakeRect(kCardPad, iy, inner, 22); iy += 22 + 4;
    _engineDesc.frame = NSMakeRect(kCardPad, iy, inner, 18); iy += 18 + 14;
    _enginePopup.frame = NSMakeRect(kCardPad - 4, iy, inner + 8, 32); iy += 32;
    if (custom) {
        iy += 10;
        _customBox.frame = NSMakeRect(kCardPad, iy, inner, 40);
        _customField.frame = NSMakeRect(14, 10, inner - 28, 20);
        iy += 40;
    }
    if (err) { iy += 8; _errorLabel.frame = NSMakeRect(kCardPad, iy, inner, 16); iy += 16; }
    iy += 12;
    _previewLabel.frame = NSMakeRect(kCardPad, iy, inner, 16);
    y += h + 14;

    // Home and new tabs card
    h = kCardPad + 22 + 4 + 18 + 14 + 40 + 14 + 32 + kCardPad;
    _homeCard.frame = NSMakeRect(kPad, y, cw, h);
    iy = kCardPad;
    _homeTitle.frame = NSMakeRect(kCardPad, iy, inner, 22); iy += 22 + 4;
    _homeDesc.frame = NSMakeRect(kCardPad, iy, inner, 18); iy += 18 + 14;
    _homepageBox.frame = NSMakeRect(kCardPad, iy, inner, 40);
    _homepageField.frame = NSMakeRect(14, 10, inner - 28, 20);
    iy += 40 + 14;
    _tabKindLabel.frame = NSMakeRect(kCardPad, iy + 7, 150, 18);
    _tabKindPopup.frame = NSMakeRect(kCardPad + 150, iy, inner - 150, 32);
    y += h + 14;

    // Downloads card
    h = kCardPad + 22 + 4 + 18 + 14 + 40 + kCardPad;
    _downloadsCard.frame = NSMakeRect(kPad, y, cw, h);
    iy = kCardPad;
    _downloadTitle.frame = NSMakeRect(kCardPad, iy, inner, 22); iy += 22 + 4;
    _downloadDesc.frame = NSMakeRect(kCardPad, iy, inner, 18); iy += 18 + 14;
    _downloadPathLabel.frame = NSMakeRect(kCardPad, iy + 10, inner - 116, 20);
    _chooseFolderButton.frame = NSMakeRect(cw - kCardPad - 100, iy + 4, 100, 32);
    y += h + 14;

    // Privacy card
    const CGFloat rowH = 36;
    h = kCardPad + 22 + 4 + 18 + 16 + 4 * rowH + kCardPad;
    _privacyCard.frame = NSMakeRect(kPad, y, cw, h);
    iy = kCardPad;
    _privacyTitle.frame = NSMakeRect(kCardPad, iy, inner, 22); iy += 22 + 4;
    _privacyDesc.frame = NSMakeRect(kCardPad, iy, inner, 18); iy += 18 + 16;
    NSArray<NSSwitch *> *switches = @[_shieldSwitch, _cookieSwitch, _popupSwitch, _suggestSwitch];
    for (NSInteger i = 0; i < (NSInteger)switches.count; i++) {
        switches[i].frame = NSMakeRect(inner - 42, iy + (rowH - 22) / 2, 42, 22);
        if (i < (NSInteger)self.privacyRows.count)
            self.privacyRows[i].frame = NSMakeRect(kCardPad, iy + (rowH - 18) / 2, inner - 60, 18);
        iy += rowH;
    }
    y += h + 14;

    // Default browser card
    h = 84;
    _browserCard.frame = NSMakeRect(kPad, y, cw, h);
    _browserIcon.frame = NSMakeRect(kCardPad, (h - 24) / 2, 24, 24);
    _browserTitle.frame = NSMakeRect(kCardPad + 38, 22, inner - 38 - 150, 22);
    _browserStatus.frame = NSMakeRect(kCardPad + 38, 44, inner - 38 - 150, 18);
    _browserButton.frame = NSMakeRect(cw - kCardPad - 140, (h - 40) / 2, 140, 40);
    y += h + 14;

    // Import card
    h = 84;
    _importCard.frame = NSMakeRect(kPad, y, cw, h);
    _importTitle.frame = NSMakeRect(kCardPad, 22, inner - 150, 22);
    _importDesc.frame = NSMakeRect(kCardPad, 44, inner - 150, 18);
    _importButton.frame = NSMakeRect(cw - kCardPad - 120, (h - 40) / 2, 120, 40);
    y += h + 14;

    // Reset card
    h = kCardPad + 22 + 6 + 52 + 16 + 44 + kCardPad;
    _resetCard.frame = NSMakeRect(kPad, y, cw, h);
    CGFloat ry = kCardPad;
    _resetTitle.frame = NSMakeRect(kCardPad, ry, inner, 22); ry += 22 + 6;
    _resetDesc.frame = NSMakeRect(kCardPad, ry, inner, 52); ry += 52 + 16;
    _resetButton.frame = NSMakeRect(kCardPad, ry, 170, 44);
    y += h + 96;   // leave room for the fixed footer

    self.doc.frame = NSMakeRect(0, 0, kW, MAX(y, self.contentView.bounds.size.height));

    _versionLabel.frame = NSMakeRect(kPad, 10, 200, 16);
    _doneButton.frame = NSMakeRect(kW - kPad - 120, 0, 120, 40);
}

#pragma mark Import

- (void)importFromBrowser:(id)sender {
    (void)sender;
    [SaturnImporter presentImportDialogFromWindow:self];
}

#pragma mark Default browser

- (void)refreshDefaultBrowserRow {
    BOOL isDefault = [SaturnDefaultBrowser isDefault];
    NSString *other = [SaturnDefaultBrowser currentDefaultName];
    _browserStatus.stringValue = isDefault ? @"Saturn opens the links you click in other apps."
                                           : (other.length ? [NSString stringWithFormat:@"%@ is your default browser.", other] : @"Saturn isn't your default browser.");
    NSImage *img = [NSImage imageWithSystemSymbolName:isDefault ? @"checkmark.circle.fill" : @"globe" accessibilityDescription:nil];
    _browserIcon.image = img;
    _browserButton.hidden = isDefault;
}

- (void)makeDefaultBrowser:(id)sender {
    (void)sender;
    _browserButton.enabled = NO;
    _browserStatus.stringValue = @"Confirm the change in the macOS dialog…";
    [SaturnDefaultBrowser makeDefaultWithCompletion:^(BOOL now, NSError *error) {
        self.browserButton.enabled = YES;
        [self refreshDefaultBrowserRow];
        if (!now) {
            NSAlert *alert = [[NSAlert alloc] init];
            alert.messageText = @"Choose Saturn as your default browser";
            alert.informativeText = [NSString stringWithFormat:@"%@\n\nIn System Settings, open Desktop & Dock and choose Saturn under Default web browser. If Saturn is missing, move Saturn.app to Applications and open it once.", error.localizedDescription ?: @"The change was not confirmed."];
            [alert addButtonWithTitle:@"Open System Settings"];
            [alert addButtonWithTitle:@"Cancel"];
            [alert beginSheetModalForWindow:self completionHandler:^(NSModalResponse response) {
                if (response == NSAlertFirstButtonReturn) [[NSWorkspace sharedWorkspace] openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.Desktop-Settings.extension"]];
            }];
        }
    }];
}

#pragma mark Search engine

- (void)loadCurrent {
    SaturnSettings *s = SaturnSettings.shared;
    NSInteger idx = 0;
    NSArray<SaturnSearchEngineInfo *> *all = SaturnSearchEngineInfo.allEngines;
    for (NSInteger i = 0; i < (NSInteger)all.count; i++) if (all[i].engine == s.defaultEngine) { idx = i; break; }
    [_enginePopup selectItemAtIndex:idx];
    _customField.stringValue = s.customTemplate ?: @"";
    _customBox.hidden = (s.defaultEngine != SaturnSearchEngineCustom);
    _errorLabel.stringValue = @"";

    _homepageField.stringValue = s.homepageURL ?: @"";
    [_tabKindPopup selectItemAtIndex:(s.newTabPage == SaturnNewTabPageBlank ? 1 : 0)];
    _downloadPathLabel.stringValue = s.downloadsDirectoryURL.path.lastPathComponent.length ? s.downloadsDirectoryURL.path : @"Downloads";

    SaturnShield *shield = [SaturnShield shared];
    _shieldSwitch.state = shield.isShieldGloballyEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    _cookieSwitch.state = shield.blockCookieNotices ? NSControlStateValueOn : NSControlStateValueOff;
    _popupSwitch.state = shield.blockPopups ? NSControlStateValueOn : NSControlStateValueOff;
    _suggestSwitch.state = s.searchSuggestionsEnabled ? NSControlStateValueOn : NSControlStateValueOff;

    [self updatePreview];
    [self refreshDefaultBrowserRow];
    [self relayout];
}

- (SaturnSearchEngineInfo *)selectedInfo { return SaturnSearchEngineInfo.allEngines[_enginePopup.indexOfSelectedItem]; }

- (void)updatePreview {
    SaturnSearchEngineInfo *info = [self selectedInfo];
    NSString *tmpl = info.templateURL;
    if (info.engine == SaturnSearchEngineCustom) tmpl = _customField.stringValue.length ? _customField.stringValue : @"https://example.com/search?q=%s";
    NSString *sample = [[tmpl stringByReplacingOccurrencesOfString:@"%s" withString:@"hello%20saturn"] stringByReplacingOccurrencesOfString:@"%q" withString:@"hello%20saturn"];
    _previewLabel.stringValue = [@"Example: " stringByAppendingString:sample];
}

// Picking an engine applies it straight away. A custom address is only saved once it is valid.
- (void)applyEngine {
    SaturnSearchEngineInfo *info = [self selectedInfo];
    SaturnSettings *s = SaturnSettings.shared;
    NSString *error = @"";
    if (info.engine == SaturnSearchEngineCustom) {
        NSString *t = [_customField.stringValue stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (!t.length) error = @"Enter a web address for your search.";
        else if (![t containsString:@"%s"] && ![t containsString:@"%q"]) error = @"Put %s where your search should go, like https://example.com/search?q=%s";
        if (error.length) { _errorLabel.stringValue = error; [self relayout]; return; }
        s.customTemplate = t;
    }
    s.defaultEngine = info.engine;
    [s save];
    if (_errorLabel.stringValue.length) { _errorLabel.stringValue = @""; [self relayout]; }
}

- (void)engineChanged:(id)sender {
    (void)sender;
    _customBox.hidden = ([self selectedInfo].engine != SaturnSearchEngineCustom);
    _errorLabel.stringValue = @"";
    [self updatePreview];
    [self relayout];
    if (!_customBox.hidden) { [self makeFirstResponder:_customField]; }
    [self applyEngine];
}

#pragma mark Home, downloads and privacy

- (void)applyHomepage {
    NSString *raw = [_homepageField.stringValue stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    SaturnSettings *s = SaturnSettings.shared;
    if (raw.length && ![raw containsString:@"://"]) raw = [@"https://" stringByAppendingString:raw];
    s.homepageURL = raw;
    [s save];
}

- (void)newTabChanged:(id)sender {
    (void)sender;
    SaturnSettings.shared.newTabPage = (_tabKindPopup.indexOfSelectedItem == 1) ? SaturnNewTabPageBlank : SaturnNewTabPageHome;
    [SaturnSettings.shared save];
}

- (void)chooseDownloadFolder:(id)sender {
    (void)sender;
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.canChooseFiles = NO;
    panel.canChooseDirectories = YES;
    panel.allowsMultipleSelection = NO;
    panel.canCreateDirectories = YES;
    panel.prompt = @"Choose";
    panel.directoryURL = SaturnSettings.shared.downloadsDirectoryURL;
    [panel beginSheetModalForWindow:self completionHandler:^(NSModalResponse result) {
        if (result != NSModalResponseOK || !panel.URL) return;
        SaturnSettings.shared.downloadFolderPath = panel.URL.path;
        [SaturnSettings.shared save];
        self.downloadPathLabel.stringValue = panel.URL.path;
    }];
}

- (void)privacyChanged:(id)sender {
    (void)sender;
    SaturnShield *shield = [SaturnShield shared];
    shield.isShieldGloballyEnabled = (_shieldSwitch.state == NSControlStateValueOn);
    shield.blockCookieNotices = (_cookieSwitch.state == NSControlStateValueOn);
    shield.blockPopups = (_popupSwitch.state == NSControlStateValueOn);
    [shield saveSettings];
    SaturnSettings.shared.searchSuggestionsEnabled = (_suggestSwitch.state == NSControlStateValueOn);
    [SaturnSettings.shared save];
}

- (void)controlTextDidChange:(NSNotification *)obj {
    if (obj.object == _customField) {
        [self updatePreview];
        [self applyEngine];
    }
}

- (void)controlTextDidEndEditing:(NSNotification *)obj {
    if (obj.object == _homepageField) [self applyHomepage];
}

#pragma mark Reset

- (void)resetTapped:(id)sender {
    (void)sender;
    NSAlert *a = [[NSAlert alloc] init];
    a.alertStyle = NSAlertStyleWarning;
    a.messageText = @"Reset Saturn?";
    a.informativeText = @"This clears your history, bookmarks, cookies and site data, saved settings and your sign-in, closes all windows, and starts setup again. Files you downloaded are not deleted. It can't be undone.";
    NSButton *go = [a addButtonWithTitle:@"Reset Saturn"];
    go.hasDestructiveAction = YES;
    [a addButtonWithTitle:@"Cancel"];
    if ([a runModal] != NSAlertFirstButtonReturn) return;
    [self close:nil];
    [(SaturnAppDelegate *)NSApp.delegate resetBrowserAndRestartSetup];
}

#pragma mark Showing

- (void)showForWindow:(NSWindow *)parent {
    [self loadCurrent];
    if (parent) [parent beginSheet:self completionHandler:nil];
    else { [self center]; [self makeKeyAndOrderFront:nil]; [NSApp activateIgnoringOtherApps:YES]; }
}

- (void)showStandalone {
    [self loadCurrent];
    [self center];
    [self makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
}

- (IBAction)close:(id)sender {
    (void)sender;
    if (self.sheetParent) [self.sheetParent endSheet:self];
    else [self orderOut:nil];
}

@end
