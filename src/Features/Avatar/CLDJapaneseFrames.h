// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
static void CLDDrawAkari(CGContextRef context, CGColorRef accent, CGColorRef light) {
    CGContextSetFillColorWithColor(context, accent);
    CGContextFillEllipseInRect(context, CGRectMake(-6, -8, 12, 12));
    CGContextSetStrokeColorWithColor(context, light);
    CGContextSetLineWidth(context, 1.1);
    CGContextStrokeEllipseInRect(context, CGRectMake(-6, -8, 12, 12));
    CGContextStrokeEllipseInRect(context, CGRectMake(-2.5, -8, 5, 12));
    CGContextMoveToPoint(context, -4.5, -9);
    CGContextAddLineToPoint(context, 4.5, -9);
    CGContextMoveToPoint(context, -3.2, 5.2);
    CGContextAddLineToPoint(context, 3.2, 5.2);
    CGContextMoveToPoint(context, 0, 5.2);
    CGContextAddLineToPoint(context, 0, 8);
    CGContextStrokePath(context);
}

static void CLDDrawTsukisagi(CGContextRef context, CGColorRef accent, CGColorRef light) {
    CGContextSetFillColorWithColor(context, accent);
    CGContextMoveToPoint(context, 1, -8.8);
    CGContextAddCurveToPoint(context, 12, -9, 10, 7, 0, 5);
    CGContextAddCurveToPoint(context, -11, 3, -13, -7, -7, -9);
    CGContextAddCurveToPoint(context, -10, -1, -3, 5, 1, -8.8);
    CGContextClosePath(context);
    CGContextFillPath(context);
    CGContextSetStrokeColorWithColor(context, light);
    CGContextSetLineWidth(context, 1.35);
    CGContextMoveToPoint(context, -13, 1);
    CGContextAddQuadCurveToPoint(context, -8, 0, -4, 3);
    CGContextAddQuadCurveToPoint(context, -2, 2, 0, 0);
    CGContextAddQuadCurveToPoint(context, 4, -3, 6, 0);
    CGContextAddLineToPoint(context, 9.5, 0.6);
    CGContextStrokePath(context);
}

static void CLDDrawMomiji(CGContextRef context, CGColorRef accent, CGColorRef light) {
    const CGPoint points[] = {{0,-10}, {2,-4}, {7,-7}, {4.8,-1}, {9.1,-1.5}, {5,2.4}, {4.4,5.1},
                              {0,3.8}, {-4.4,5.1}, {-5,2.4}, {-9.1,-1.5}, {-4.8,-1}, {-7,-7}, {-2,-4}};
    CGContextSetFillColorWithColor(context, accent);
    CGContextAddLines(context, points, sizeof(points) / sizeof(points[0]));
    CGContextClosePath(context);
    CGContextFillPath(context);
    CGContextSetStrokeColorWithColor(context, light);
    CGContextSetLineWidth(context, 0.95);
    CGContextMoveToPoint(context, 0, -7);
    CGContextAddLineToPoint(context, 0, 7.5);
    CGContextMoveToPoint(context, -4.4, -2.6);
    CGContextAddLineToPoint(context, 0, 2.4);
    CGContextAddLineToPoint(context, 4.4, -2.6);
    CGContextStrokePath(context);
}

static void CLDDrawAsanoha(CGContextRef context, CGColorRef accent, CGColorRef light) {
    CGContextSetStrokeColorWithColor(context, accent);
    CGContextSetLineWidth(context, 1.2);
    for (NSInteger rail = -1; rail <= 1; rail += 2) {
        CGContextMoveToPoint(context, -12, rail * 2.4);
        CGContextAddLineToPoint(context, 12, rail * 2.4);
    }
    CGContextStrokePath(context);
    CGContextSetStrokeColorWithColor(context, light);
    CGContextSetLineWidth(context, 0.95);
    for (NSUInteger i = 0; i < 6; i++) {
        CGFloat angle = i * M_PI / 3 - M_PI_2;
        CGPoint from = CLDFramePoint(angle, 8), to = CLDFramePoint(angle + M_PI / 3, 8);
        CGPoint bend = CLDFramePoint(angle + M_PI / 6, 3.6);
        CGContextMoveToPoint(context, from.x, from.y);
        CGContextAddLineToPoint(context, to.x, to.y);
        CGContextMoveToPoint(context, from.x, from.y);
        CGContextAddLineToPoint(context, bend.x, bend.y);
        CGContextAddLineToPoint(context, to.x, to.y);
        CGContextMoveToPoint(context, bend.x, bend.y);
        CGContextAddLineToPoint(context, 0, 0);
    }
    CGContextStrokePath(context);
}

static void CLDDrawKoikawa(CGContextRef context, CGColorRef accent, CGColorRef light) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    CGContextSetStrokeColorWithColor(context, light);
    CGContextSetFillColorWithColor(context, light);
    CGContextSetLineWidth(context, 1);
    CGContextMoveToPoint(context, -11, 1.5);
    CGContextAddCurveToPoint(context, -9, -5, -2, -7, 4.5, -2.5);
    CGContextAddQuadCurveToPoint(context, 9, -3.5, 12, -6.5);
    CGContextAddQuadCurveToPoint(context, 11, -1.5, 9, 0.5);
    CGContextAddQuadCurveToPoint(context, 10, 2.5, 10, 5.5);
    CGContextAddQuadCurveToPoint(context, 7, 2.5, 4, 0.5);
    CGContextAddCurveToPoint(context, -1.5, -1.8, -4, 6, -11, 1.5);
    CGContextClosePath(context);
    CGContextFillPath(context);
    CGContextSetFillColorWithColor(context, accent);
    CGContextFillEllipseInRect(context, CGRectMake(-7.3, -2.8, 4.1, 2.6));
    CGContextFillEllipseInRect(context, CGRectMake(-9, 0, 1.8, 1.8));
    CGContextFillEllipseInRect(context, CGRectMake(-2.4, -2.9, 2.4, 1.8));
    CGContextMoveToPoint(context, -3.5, 6.7);
    CGContextAddQuadCurveToPoint(context, 0.8, 8, 4.1, 5.1);
    CGContextStrokePath(context);
}

static void CLDDrawTsubaki(CGContextRef context, CGColorRef accent, CGColorRef light) {
    CGContextSetFillColorWithColor(context, light);
    CGContextMoveToPoint(context, -3, 2);
    CGContextAddQuadCurveToPoint(context, -11, -4, -13, 2);
    CGContextAddQuadCurveToPoint(context, -8, 6, -3, 2);
    CGContextMoveToPoint(context, 3, 2);
    CGContextAddQuadCurveToPoint(context, 11, -5, 13, 0.5);
    CGContextAddQuadCurveToPoint(context, 9, 6, 3, 2);
    CGContextFillPath(context);
    CGContextSetFillColorWithColor(context, accent);
    for (NSUInteger petal = 0; petal < 5; petal++) {
        CGContextMoveToPoint(context, 0, 2.1);
        CGContextAddCurveToPoint(context, -8.2, -6.8, -3, -11, 0, -7.5);
        CGContextAddCurveToPoint(context, 4, -10, 7.7, -4.5, 0, 2.1);
        CGContextFillPath(context);
        CGContextRotateCTM(context, 2 * M_PI / 5);
    }
    CGContextSetFillColorWithColor(context, light);
    CGContextFillEllipseInRect(context, CGRectMake(-1.7, -1.7, 3.4, 3.4));
}

typedef struct {
    NSString * __unsafe_unretained ID;
    NSString * __unsafe_unretained english;
    NSString * __unsafe_unretained russian;
    NSString * __unsafe_unretained japanese;
    uint32_t accent;
    uint32_t light;
    void (*draw)(CGContextRef, CGColorRef, CGColorRef);
    NSUInteger copies;
    CGFloat angle;
    CGFloat gap;
} CLDJapaneseFrame;

static const CLDJapaneseFrame CLDJapaneseFrames[] = {
    {@"akari", @"Akari Lanterns", @"Фонари Акари", @"灯りの提灯", 0xD7784B, 0xFFD8A3, CLDDrawAkari, 4, -1.14, 11},
    {@"tsukisagi", @"Moon and Heron", @"Луна и цапля", @"月と白鷺", 0x91A6E5, 0xE2E9FF, CLDDrawTsukisagi, 2, -0.92, 12},
    {@"momiji", @"Maple Afterglow", @"Кленовый закат", @"紅葉の残照", 0xDA583B, 0xFFD183, CLDDrawMomiji, 3, -2.04, 12},
    {@"asanoha", @"Asanoha Weave", @"Узор Асаноха", @"麻の葉文様", 0x47A76A, 0xDAF6D6, CLDDrawAsanoha, 6, -M_PI_2, 9.7},
    {@"koikawa", @"Koi Current", @"Течение карпов кои", @"錦鯉の流れ", 0xE26958, 0xFFF3DE, CLDDrawKoikawa, 2, -2.42, 12},
    {@"tsubaki", @"Winter Camellia", @"Зимняя камелия", @"冬椿", 0xE03B71, 0xF5DFAB, CLDDrawTsubaki, 3, -0.94, 12},
};

static const NSUInteger CLDJapaneseFrameCount = sizeof(CLDJapaneseFrames) / sizeof(CLDJapaneseFrames[0]);

static void CLDDrawJapaneseFrame(CGContextRef context, CGPathRef contour, CGFloat radius, const CLDJapaneseFrame *spec,
                                 CGColorRef accent, CGColorRef light) {
    CGContextSetLineCap(context, kCGLineCapRound);
    CGContextSetLineJoin(context, kCGLineJoinRound);
    for (NSUInteger i = 0; i < spec->copies; i++) {
        CGContextSaveGState(context);
        CLDPositionFrameMotif(context, contour, radius, spec->angle + i * 2 * M_PI / spec->copies, spec->gap);
        if (spec->copies > 2 && i % 2) CGContextScaleCTM(context, 0.78, 0.78);
        spec->draw(context, accent, light);
        CGContextRestoreGState(context);
    }
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
