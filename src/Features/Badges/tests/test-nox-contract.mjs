// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
// Portable contract checks. UIKit layout and recycled cells still require device tests.
import {strict as assert} from "node:assert";
import {existsSync, readFileSync} from "node:fs";
import {test} from "node:test";

const source = path => readFileSync(new URL("../" + path, import.meta.url), "utf8");
const backend = new URL("../../../../server/badges-worker/appearance.mjs", import.meta.url);
const serverName = existsSync(backend) ? (await import(backend)).visualName : null;

test("NFC, trim, Unicode scalar boundaries and reserved symbols", () => {
    const policy = source("CLDNoxStyle.h");
    // Exercise the exact character classes passed to ICU, also in the iOS-only repo.
    const classes = [...policy.matchAll(/regularExpressionWithPattern:@"([^"]+)"/g)]
        .map(match => new RegExp(JSON.parse('"' + match[1] + '"'), "u"));
    assert.equal(classes.length, 2);
    const [blocked, visible] = classes;
    assert.match(policy, /precomposedStringWithCanonicalMapping/);
    assert.match(policy, /NSUTF32LittleEndianStringEncoding/);
    assert.match(policy, /bytes > 32 \* sizeof\(uint32_t\)/);
    assert.match(policy, /hasPrefix:@"@"/);
    const examples = [
        [" \uFEFFАкира\u3000", "Акира"], ["Nox", "Nox"], ["e\u0301", "é"],
        ["雪🌙", "雪🌙"], ["🌙".repeat(32), "🌙".repeat(32)], ["🌙".repeat(33), null],
        ["e\u0301".repeat(32), "é".repeat(32)], ["A" + "\u0301".repeat(34), null],
        ["   @NoxTester", null], ["", null], ["—", null], ["demo\u200B", null],
        ["a\u2028b", null], ["x\u2800", null], ["\u3164x", null], ["test✔", null],
        ["test✓", null], ["test☑", null], ["test✅", null], ["1".repeat(129), null]
    ];
    for (const [raw, expected] of examples) {
        const n = raw.normalize("NFC").trim();
        const observed = raw.length > 128 || [...n].length > 32 || n.startsWith("@") ||
            blocked.test(n) || !visible.test(n) ? null : n;
        assert.equal(observed, expected, JSON.stringify(raw));
        if (serverName) assert.equal(serverName(raw), expected, JSON.stringify(raw));
    }
});

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
test("notice identity requires an unambiguous event actor even on label reuse", () => {
    const notice = source("CLDNoticeNames.x");
    assert.doesNotMatch(notice, /uidForDisplayName:/);
    assert.match(notice, /uidFromUser:actor/);
    assert.match(notice, /uid && !\[uid isEqual:candidate\]\) return nil/);
    assert.match(notice, /ours && uid && \[uid isEqual:objc_getAssociatedObject/);
    assert.match(notice, /if \(ours\) CLDWriteNoticeLabel\(l, original\)/);
});

test("social updates check HTTP, document shape, and request order before replacing cache", () => {
    const social = source("CLDSocial.m");
    assert.match(social, /if \(e \|\| http.statusCode != 200 \|\| !d.length\) return/);
    assert.match(social, /@"X-Nox-Snapshot"/);
    assert.match(social, /!doc.count && !complete/);
    assert.match(social, /if \(!CLDValidSocialMap\(j, complete\)\) return/);
    assert.match(social, /read < gMeAppliedRead/);
    assert.match(social, /read < gRecAppliedRead/);
});

test("a palette alone cannot start either motion layer", () => {
    const badge = source("CLDBadgeHook.x");
    assert.match(badge, /flow = CLDNoxStops\(style.noxEffect\);/);
    assert.match(badge, /animated = .*flow.count > 1;/);
    for (const layer of ["Sheen", "Particles"])
        assert.ok(badge.includes("CLDNick" + layer + "(label, animated, flow"));
});

test("only private, current, verified responses update per-account policy", () => {
    const gate = source("../Guard/CLDVersionGate.m");
    assert.doesNotMatch(gate, /status\[@"revoked_uids"\]/);
    assert.match(gate, /CLDApplyGateStatus\(releases, nil\)/);
    assert.match(gate, /CLDApplyGateStatus\(nil, accounts\)/);
    assert.match(gate, /X-KyoTok-Verify/);
    assert.match(gate, /!error && releases/);
    assert.match(gate, /http.statusCode != 200/);
    assert.match(gate, /generation != attempt/);
    assert.match(gate, /!\[uid isEqual:CLDCurrentTikTokUID\(\)\]/);
    assert.match(gate, /!\[proof isEqual:CLDVerifyToken\(uid\)\]/);
});

test("report actions follow the keyboard and both text inputs have a Done button", () => {
    const report = source("../../UI/Components/CLDReleaseReport.m");
    const editor = source("../../UI/Components/CLDAppearanceEditors.m");
    assert.match(editor, /footer.bottomAnchor constraintLessThanOrEqualToAnchor:view.keyboardLayoutGuide.topAnchor/);
    assert.equal(report.match(/inputAccessoryView = \[self inputToolbar\]/g)?.length, 2);
    assert.match(report, /UIBarButtonSystemItemDone/);
});
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
