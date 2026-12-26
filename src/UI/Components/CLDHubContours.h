// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#pragma once

// KyoHub's light field in normalized coordinates. The grid only locates the
// boundary. The final curves are drawn at the device's native resolution.
#include <math.h>
#include <stdint.h>
#include <string.h>

enum {
    CLDHubX = 44, CLDHubY = 62, CLDHubPad = 8,
    CLDHubCols = CLDHubX + 2 * CLDHubPad + 1,
    CLDHubRows = CLDHubY + 2 * CLDHubPad + 1,
    CLDHubCells = CLDHubCols * CLDHubRows,
    CLDHubEdges = CLDHubCells * 2
};

typedef struct { float x, y, rx, ry, phase; } CLDHubShape;
typedef struct {
    float values[CLDHubCells];
    int16_t neighbors[CLDHubEdges][2];
} CLDHubGrid;
typedef struct {
    CLDHubShape from[2], to[2], filament;
    float elapsed, duration, age, lifetime, dx, dy;
    int join;
    uint32_t seed;
} CLDHubScene;

static const CLDHubShape CLDHubIdle[2] = {{.90f,.91f,.30f,.30f,.50f}, {.12f,.99f,.26f,.23f,2.4f}};
static const float CLDHubAnchors[][2] = {
    {.88f,.85f}, {.96f,.57f}, {.99f,.29f}, {.58f,1.03f}, {.26f,.99f}, {.04f,.71f}
};

static inline float CLDHubRand(CLDHubScene *s, float lo, float hi) {
    s->seed = s->seed * UINT32_C(1664525) + UINT32_C(1013904223);
    return lo + (hi - lo) * (float)(s->seed >> 8) * (1.0f / 16777216.0f);
}

static inline const float *CLDHubAnchor(CLDHubScene *s) {
    CLDHubRand(s, 0, 1);
    return CLDHubAnchors[(s->seed >> 16) % (sizeof(CLDHubAnchors) / sizeof(*CLDHubAnchors))];
}

static inline void CLDHubNewPair(CLDHubScene *s) {
    const float *p = CLDHubAnchor(s);
    float x = p[0], y = p[1];
    for (int i = 0; i < 2; i++) {
        if (i == 1) {
            if (s->join) {
                x += CLDHubRand(s, -.15f, .15f);
                y += CLDHubRand(s, .06f, .22f) * (y > .75f ? -1 : 1);
            } else {
                float best = -1;
                for (size_t j = 0; j < sizeof(CLDHubAnchors) / sizeof(*CLDHubAnchors); j++) {
                    const float *q = CLDHubAnchors[j];
                    float dx = q[0] - p[0], dy = q[1] - p[1], distance = dx*dx + dy*dy;
                    if (distance > best) { best = distance; x = q[0]; y = q[1]; }
                }
            }
        }
        s->to[i].x = x + CLDHubRand(s, -.035f, .035f);
        s->to[i].y = y + CLDHubRand(s, -.035f, .035f);
        s->to[i].rx = CLDHubRand(s, .21f, .31f);
        s->to[i].ry = CLDHubRand(s, .19f, .29f);
        s->to[i].phase = s->from[i].phase + CLDHubRand(s, -1.5f, 1.5f);
    }
}

static inline void CLDHubStart(CLDHubScene *s, uint32_t seed) {
    memset(s, 0, sizeof(*s));
    s->seed = seed;
    s->join = 1;
    memcpy(s->from, CLDHubIdle, sizeof(CLDHubIdle));
    CLDHubNewPair(s);
    s->duration = CLDHubRand(s, 4.f, 4.9f);
}

static inline float CLDHubMix(float a, float b, float t) { return a + (b - a) * t; }

static inline int CLDHubAdvance(CLDHubScene *s, float delta, CLDHubShape shapes[3]) {
    s->elapsed += delta;
    if (s->elapsed >= s->duration) {
        s->elapsed -= s->duration;
        memcpy(s->from, s->to, sizeof(s->to));
        s->join = !s->join;
        CLDHubNewPair(s);
        s->duration = CLDHubRand(s, 4.7f, 7.2f);
    }
    float t = s->elapsed / s->duration;
    t = t * t * (3 - 2 * t);
    for (int i = 0; i < 2; i++) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        CLDHubShape a = s->from[i], b = s->to[i];
        shapes[i].x = CLDHubMix(a.x, b.x, t);
        shapes[i].y = CLDHubMix(a.y, b.y, t);
        shapes[i].rx = CLDHubMix(a.rx, b.rx, t);
        shapes[i].ry = CLDHubMix(a.ry, b.ry, t);
        shapes[i].phase = CLDHubMix(a.phase, b.phase, t);
    }
    s->age += delta;
    if (s->age >= s->lifetime) {
        const float *p = CLDHubAnchor(s);
        s->age = 0;
        s->lifetime = CLDHubRand(s, 3.5f, 6.7f);
        s->filament.x = p[0] + CLDHubRand(s, -.09f, .09f);
        s->filament.y = p[1] + CLDHubRand(s, -.16f, .02f);
        s->filament.rx = CLDHubRand(s, .075f, .155f);
        s->filament.ry = CLDHubRand(s, .07f, .14f);
        s->filament.phase = CLDHubRand(s, 0, 6.2831853f);
        s->dx = CLDHubRand(s, -.17f, .17f);
        s->dy = CLDHubRand(s, -.14f, .13f);
    }
    float life = s->age / s->lifetime;
    float size = powf(fmaxf(0, sinf(life * 3.14159265f)), 1.35f);
    if (size <= .04f) return 2;
    shapes[2] = s->filament;
    shapes[2].x += s->dx * life;
    shapes[2].y += s->dy * life;
    shapes[2].rx *= size;
    shapes[2].ry *= size;
    shapes[2].phase += life * 2;
    return 3;
}

static inline void CLDHubSample(CLDHubGrid *grid, const CLDHubShape *shapes, int count,
                                float pointerX, float pointerY) {
    float *field = grid->values, centers[CLDHubCols];
    // The outermost row and column stay positive to close contours offscreen.
    for (int i = 0; i < CLDHubCells; i++) field[i] = 4;
    for (int n = 0; n < count; n++) {
        CLDHubShape s = shapes[n];
        float cx = s.x + pointerX * (n == 1 ? -.11f : .11f), cy = s.y + pointerY * .13f;
        for (int col = 1; col < CLDHubCols - 1; col++) {
            float x = (float)(col - CLDHubPad) / CLDHubX;
            centers[col] = cy + s.ry * (.17f * cosf(x * 13 + s.phase) + .1f * sinf(x * 23 - s.phase));
        }
        for (int row = 1; row < CLDHubRows - 1; row++) {
            float y = (float)(row - CLDHubPad) / CLDHubY;
            float center = cx + s.rx * (.18f * sinf(y * 12 - s.phase) + .14f * cosf(y * 20 + s.phase));
            for (int col = 1; col < CLDHubCols - 1; col++) {
                float x = (float)(col - CLDHubPad) / CLDHubX;
                float dx = (x - center) / s.rx, dy = (y - centers[col]) / s.ry;
                float distance = dx * dx + dy * dy - 1;
                int index = row * CLDHubCols + col;
                float previous = field[index], blend = fmaxf(0, .82f - fabsf(distance - previous));
                field[index] = fminf(distance, previous) - blend * blend / 3.28f;
            }
        }
    }
}

// An edge shared by two cells has exactly two neighbours. Even edge indices
// are horizontal and odd ones are vertical. No per-frame arrays of objects.
static inline void CLDHubConnect(CLDHubGrid *grid) {
    static const int8_t crossing[16][4] = {
        {-1}, {3,0,-1}, {0,1,-1}, {3,1,-1}, {1,2,-1}, {3,0,1,2}, {0,2,-1}, {3,2,-1},
        {2,3,-1}, {0,2,-1}, {0,1,2,3}, {2,1,-1}, {1,3,-1}, {1,0,-1}, {0,3,-1}, {-1}
    };
    memset(grid->neighbors, 0xff, sizeof(grid->neighbors));
    const float *f = grid->values;
    for (int row = 0; row < CLDHubRows - 1; row++) {
        for (int col = 0; col < CLDHubCols - 1; col++) {
            int a = row * CLDHubCols + col, b = a + 1, d = a + CLDHubCols, c = d + 1;
            int mask = (f[a]<0) | ((f[b]<0)<<1) | ((f[c]<0)<<2) | ((f[d]<0)<<3);
            if (mask == 0 || mask == 15) continue;
            if ((mask == 5 || mask == 10) && f[a]+f[b]+f[c]+f[d] < 0) mask = 15 - mask;
            int edges[] = {2*a, 2*b+1, 2*d, 2*a+1};
            const int8_t *pair = crossing[mask];
            for (int i = 0; i < 4 && pair[i] >= 0; i += 2) {
                int x = edges[pair[i]], y = edges[pair[i+1]];
                grid->neighbors[x][grid->neighbors[x][0] >= 0] = (int16_t)y;
                grid->neighbors[y][grid->neighbors[y][0] >= 0] = (int16_t)x;
            }
        }
    }
}

static inline void CLDHubPoint(const CLDHubGrid *grid, int edge, float *x, float *y) {
    int start = edge / 2, vertical = edge & 1;
    int end = start + (vertical ? CLDHubCols : 1);
    float a = grid->values[start], b = grid->values[end], w = a / (a - b);
    *x = (start % CLDHubCols - CLDHubPad + (vertical ? 0 : w)) / CLDHubX;
    *y = (start / CLDHubCols - CLDHubPad + (vertical ? w : 0)) / CLDHubY;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
