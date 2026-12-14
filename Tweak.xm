#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <QuartzCore/QuartzCore.h>
#import <substrate.h>

#define ACC_PREFS_PATH @"/var/mobile/Library/Preferences/com.sebas.accentcolor.plist"
#define ACC_NOTIFY_NAME "com.sebas.accentcolor.prefnoti"
#define ACC_OVERLAY_TAG 0xACCE55
#define ACC_DEFAULT_HEX @"007AFF"

/*
 * These private classes exist in SpringBoard on iOS 7.1. We only declare the
 * bits we use so the compiler knows the types.
 */
@interface _UIBackdropView : UIView
@end

@interface SBControlCenterContentContainerView : UIView
@property (nonatomic, retain) _UIBackdropView *backdropView;
@property (nonatomic, retain) UIView *contentView;
@end

@interface SBNotificationCenterViewController : UIViewController
@property (nonatomic, readonly) _UIBackdropView *backdropView;
@end

@interface SBHUDView : UIView
@end

static BOOL gEnabled = YES;
static BOOL gApplyControlCenter = YES;
static BOOL gApplyNotificationCenter = YES;
static BOOL gApplyVolumeHUD = YES;
static CGFloat gOpacity = 0.8f;
static UIColor *gAccentColor = nil;
static Class gVolumeHUDClass = Nil;
static CFAbsoluteTime gLastPrefsLoad = 0.0;

#pragma mark - Color parsing

static UIColor *ACCColorFromHex(NSString *hex) {
    if (![hex isKindOfClass:[NSString class]]) return nil;

    NSString *string = [hex stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([string hasPrefix:@"#"]) {
        string = [string substringFromIndex:1];
    } else if ([string hasPrefix:@"0x"] || [string hasPrefix:@"0X"]) {
        string = [string substringFromIndex:2];
    }

    if (string.length == 3) {
        unichar r = [string characterAtIndex:0];
        unichar g = [string characterAtIndex:1];
        unichar b = [string characterAtIndex:2];
        string = [NSString stringWithFormat:@"%C%C%C%C%C%C", r, r, g, g, b, b];
    }

    if (string.length != 6) return nil;

    unsigned int value = 0;
    NSScanner *scanner = [NSScanner scannerWithString:string];
    if (![scanner scanHexInt:&value] || !scanner.isAtEnd) return nil;

    return [UIColor colorWithRed:((value >> 16) & 0xFF) / 255.0f
                           green:((value >> 8) & 0xFF) / 255.0f
                            blue:(value & 0xFF) / 255.0f
                           alpha:1.0f];
}

#pragma mark - Preferences

static void ACCLoadPrefs(void) {
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:ACC_PREFS_PATH];
    if (![prefs isKindOfClass:[NSDictionary class]]) prefs = nil;

    id value = [prefs objectForKey:@"Enabled"];
    gEnabled = value ? [value boolValue] : YES;

    value = [prefs objectForKey:@"ApplyControlCenter"];
    gApplyControlCenter = value ? [value boolValue] : YES;

    value = [prefs objectForKey:@"ApplyNotificationCenter"];
    gApplyNotificationCenter = value ? [value boolValue] : YES;

    value = [prefs objectForKey:@"ApplyVolumeHUD"];
    gApplyVolumeHUD = value ? [value boolValue] : YES;

    value = [prefs objectForKey:@"Opacity"];
    if (value) {
        CGFloat opacity = [value floatValue];
        if (opacity < 0.0f) opacity = 0.0f;
        if (opacity > 1.0f) opacity = 1.0f;
        gOpacity = opacity;
    } else {
        gOpacity = 0.8f;
    }

    NSString *hex = [prefs objectForKey:@"HexColor"];
    UIColor *color = ACCColorFromHex(hex);
    if (!color) color = ACCColorFromHex(ACC_DEFAULT_HEX);
    gAccentColor = color;

    gLastPrefsLoad = CFAbsoluteTimeGetCurrent();
}

static void ACCRefreshPrefsIfNeeded(void) {
    if (CFAbsoluteTimeGetCurrent() - gLastPrefsLoad > 0.5) {
        ACCLoadPrefs();
    }
}

static void ACCPrefsChanged(CFNotificationCenterRef center,
                            void *observer,
                            CFStringRef name,
                            const void *object,
                            CFDictionaryRef userInfo) {
    ACCLoadPrefs();
}

#pragma mark - Overlay

/* Direct child lookup: viewWithTag: recurses, which would confuse the two
 * possible overlay containers (parent view and backdrop view). */
static UIView *ACCOverlayIn(UIView *view) {
    if (!view) return nil;
    for (UIView *subview in view.subviews) {
        if (subview.tag == ACC_OVERLAY_TAG) return subview;
    }
    return nil;
}

/*
 * Adds a colored layer over the _UIBackdropView. It is placed:
 *  - below the surface content when content is a sibling (so icons/labels
 *    stay on top),
 *  - inside the backdrop when the content lives there or when the surface has
 *    nothing else (volume HUD), so masks and rounded corners are respected.
 *
 * enabled == NO removes any overlay previously created.
 */
static void ACCApplyOverlay(UIView *backdrop, UIView *content, UIView *coverSibling, BOOL enabled) {
    if (!backdrop) return;

    UIView *parent = backdrop.superview;
    if (!parent && !content) return;

    UIView *container = nil;
    BOOL insertBelowContent = NO;

    if (parent && content && content.superview == parent) {
        container = parent;
        insertBelowContent = YES;
    } else if (content && content.superview == backdrop) {
        container = backdrop;
        insertBelowContent = YES;
    } else if (!content) {
        /* Volume HUD (and any early layout call): go inside the backdrop so
         * its masks / rounded corners clip the overlay. */
        container = backdrop;
    } else {
        container = parent ? parent : backdrop;
    }

    /* Remove leftovers from a previous layout in the other container. */
    if (parent && container != parent) {
        UIView *stale = ACCOverlayIn(parent);
        if (stale) [stale removeFromSuperview];
    }
    if (container != backdrop) {
        UIView *stale = ACCOverlayIn(backdrop);
        if (stale) [stale removeFromSuperview];
    }

    UIView *overlay = ACCOverlayIn(container);

    if (!enabled || !gAccentColor) {
        if (overlay) [overlay removeFromSuperview];
        return;
    }

    if (!overlay) {
        overlay = [[UIView alloc] init];
        overlay.tag = ACC_OVERLAY_TAG;
        overlay.userInteractionEnabled = NO;
        overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    }

    if (overlay.superview != container) {
        [container addSubview:overlay];
    }

    CGRect frame;
    if (container == parent) {
        frame = backdrop.frame;
        if (CGRectIsEmpty(frame)) frame = parent.bounds;
    } else {
        frame = backdrop.bounds;
    }
    overlay.frame = frame;

    overlay.backgroundColor = gAccentColor;
    overlay.alpha = gOpacity;

    CGFloat radius = backdrop.layer.cornerRadius;
    overlay.layer.cornerRadius = radius;
    overlay.layer.masksToBounds = (radius > 0.0f);

    if (insertBelowContent) {
        [container insertSubview:overlay belowSubview:content];
    } else if (container == parent) {
        if (coverSibling && coverSibling.superview == parent && coverSibling != backdrop) {
            [parent insertSubview:overlay aboveSubview:coverSibling];
        } else {
            [parent insertSubview:overlay aboveSubview:backdrop];
        }
    } else {
        [backdrop bringSubviewToFront:overlay];
    }
}

static void ACCApplyControlCenter(SBControlCenterContentContainerView *containerView) {
    ACCRefreshPrefsIfNeeded();
    UIView *accessibilityBackground = MSHookIvar<UIView *>(containerView, "_accessibilityBackgroundView");
    ACCApplyOverlay(containerView.backdropView,
                    containerView.contentView,
                    accessibilityBackground,
                    gEnabled && gApplyControlCenter);
}

static void ACCApplyNotificationCenter(SBNotificationCenterViewController *viewController) {
    ACCRefreshPrefsIfNeeded();
    UIView *content = MSHookIvar<UIView *>(viewController, "_contentView");
    ACCApplyOverlay(viewController.backdropView,
                    content,
                    nil,
                    gEnabled && gApplyNotificationCenter);
}

static void ACCApplyVolumeHUD(SBHUDView *hudView) {
    if (!gVolumeHUDClass) {
        gVolumeHUDClass = NSClassFromString(@"SBVolumeHUDView");
    }
    if (!gVolumeHUDClass || ![hudView isKindOfClass:gVolumeHUDClass]) return;

    ACCRefreshPrefsIfNeeded();
    _UIBackdropView *backdrop = MSHookIvar<_UIBackdropView *>(hudView, "_backdropView");
    ACCApplyOverlay(backdrop, nil, nil, gEnabled && gApplyVolumeHUD);
}

#pragma mark - Hooks

%hook SBControlCenterContentContainerView

- (void)layoutSubviews {
    %orig;
    ACCApplyControlCenter(self);
}

- (void)controlCenterDidFinishTransition {
    %orig;
    ACCApplyControlCenter(self);
}

- (void)_updateBackground {
    %orig;
    ACCApplyControlCenter(self);
}

%end

%hook SBNotificationCenterViewController

- (void)_validateBackgroundViewIfNecessary {
    %orig;
    ACCApplyNotificationCenter(self);
}

- (void)viewWillLayoutSubviews {
    %orig;
    ACCApplyNotificationCenter(self);
}

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    ACCApplyNotificationCenter(self);
}

- (void)hostDidPresent {
    %orig;
    ACCApplyNotificationCenter(self);
}

- (void)hostDidDismiss {
    %orig;
    ACCApplyNotificationCenter(self);
}

%end

%hook SBHUDView

- (void)layoutSubviews {
    %orig;
    ACCApplyVolumeHUD(self);
}

%end

%ctor {
    ACCLoadPrefs();

    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                    NULL,
                                    ACCPrefsChanged,
                                    CFSTR(ACC_NOTIFY_NAME),
                                    NULL,
                                    CFNotificationSuspensionBehaviorCoalesce);

    %init;
}
