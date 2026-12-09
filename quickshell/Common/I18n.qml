pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs.Services
import "I18nStore.js" as I18nStore

Singleton {
    id: root
    readonly property var log: Log.scoped("I18n")

    property string _resolvedLocale: "en"

    readonly property string _rawLocale: SessionData.locale === "" ? Qt.locale().name : SessionData.locale
    readonly property string _lang: _rawLocale.split(/[_-]/)[0]
    readonly property var _candidates: {
        const fullUnderscore = _rawLocale;
        const fullHyphen = _rawLocale.replace("_", "-");
        return [fullUnderscore, fullHyphen, _lang].filter(c => c && c !== "en");
    }

    readonly property var _rtlLanguages: ["ar", "he", "iw", "fa", "ur", "ps", "sd", "dv", "yi", "ku"]
    readonly property bool isRtl: _rtlLanguages.includes(_lang)

    readonly property url translationsFolder: Qt.resolvedUrl("../translations/poexports")
    readonly property url commonTranslationsFolder: Qt.resolvedUrl("../DCommon/translations/poexports")

    readonly property alias folder: dir.folder
    property var presentLocales: ({
            "en": Qt.locale("en")
        })
    readonly property bool _useNativeCatalog: typeof Quickshell.loadTranslationCatalog === "function"
    property int _revision: 0
    property bool translationsLoaded: false
    property bool commonTranslationsLoaded: false

    signal localeApplied

    property url _selectedPath: ""
    property url _commonSelectedPath: ""
    property var _probeQueue: []
    property int _probeIndex: 0
    property var _commonProbeQueue: []
    property int _commonProbeIndex: 0

    Component.onCompleted: _pickTranslation()

    FolderListModel {
        id: dir
        folder: root.translationsFolder
        nameFilters: ["*.json"]
        showDirs: false
        showDotAndDotDot: false

        onStatusChanged: if (status === FolderListModel.Ready) {
            root._loadPresentLocales();
        }
    }

    FileView {
        id: translationLoader
        path: root._selectedPath
        blockLoading: true
        printErrors: false

        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                I18nStore.setApp(parsed);
                root.translationsLoaded = true;
                root._revision++;
                root._probeQueue = [];
                log.info(`I18n: Loaded translations for '${root._resolvedLocale}' (${Object.keys(parsed).length} contexts)`);
                root._pickCommonTranslation();
                root.localeApplied();
            } catch (e) {
                log.warn(`I18n: Error parsing '${root._resolvedLocale}':`, e, "- falling back to English");
                root._fallbackToEnglish();
            }
        }

        onLoadFailed: error => {
            if (root._probeIndex + 1 < root._probeQueue.length) {
                root._probeIndex++;
                root._tryCurrentProbe();
                return;
            }
            if (root._probeQueue.length > 0) {
                root._probeQueue = [];
                root._fallbackToEnglish();
                return;
            }
            log.warn(`I18n: Failed to load '${root._resolvedLocale}' (${error}), ` + "falling back to English");
            root._fallbackToEnglish();
        }
    }

    FileView {
        id: commonTranslationLoader
        path: root._commonSelectedPath
        blockLoading: true
        printErrors: false

        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                I18nStore.setCommon(parsed);
                root.commonTranslationsLoaded = true;
                root._revision++;
                root._commonProbeQueue = [];
                log.info(`I18n: Loaded DCommon translations (${Object.keys(parsed).length} contexts)`);
            } catch (e) {
                log.warn("I18n: Error parsing DCommon translations:", e);
            }
        }

        onLoadFailed: {
            if (root._commonProbeIndex + 1 < root._commonProbeQueue.length) {
                root._commonProbeIndex++;
                root._tryCurrentCommonProbe();
                return;
            }
            root._commonProbeQueue = [];
            root._commonSelectedPath = "";
            I18nStore.setCommon(null);
            root.commonTranslationsLoaded = false;
            root._revision++;
        }
    }

    function locale() {
        if (SessionData.timeLocale)
            return Qt.locale(SessionData.timeLocale);
        return Qt.locale();
    }

    function _loadPresentLocales() {
        if (Object.keys(presentLocales).length > 1) {
            return; // already loaded
        }
        for (let i = 0; i < dir.count; i++) {
            const name = dir.get(i, "fileName"); // e.g. "zh_CN.json"
            if (name && name.endsWith(".json")) {
                const shortName = name.slice(0, -5);
                presentLocales[shortName] = Qt.locale(shortName);
            }
        }
    }

    function _dedupeCandidates(list) {
        const seen = {};
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const c = list[i];
            if (!c || c === "en" || seen[c])
                continue;
            seen[c] = true;
            out.push(c);
        }
        return out;
    }

    function _tryCurrentProbe() {
        if (_useNativeCatalog) {
            for (let i = _probeIndex; i < _probeQueue.length; i++) {
                const cand = _probeQueue[i];
                if (!cand)
                    continue;
                _resolvedLocale = cand;
                if (cand.startsWith("en")) {
                    _probeQueue = [];
                    useLocale(cand, "");
                    return;
                }
                const url = translationsFolder + "/" + cand + ".json";
                const count = Quickshell.loadTranslationCatalog("app", url);
                if (count >= 0) {
                    _probeQueue = [];
                    _selectedPath = "";
                    translationsLoaded = true;
                    _revision++;
                    log.info(`I18n: Loaded translations for '${_resolvedLocale}' (${count} contexts)`);
                    _pickCommonTranslation();
                    localeApplied();
                    return;
                }
            }
            _probeQueue = [];
            _fallbackToEnglish();
            return;
        }
        const cand = _probeQueue[_probeIndex];
        if (!cand) {
            _fallbackToEnglish();
            return;
        }
        _resolvedLocale = cand;
        if (cand.startsWith("en")) {
            _probeQueue = [];
            useLocale(cand, "");
            return;
        }
        _selectTranslationFile(translationsFolder + "/" + cand + ".json");
    }

    function _pickTranslation() {
        const queue = _dedupeCandidates(_candidates);
        if (queue.length === 0) {
            _resolvedLocale = "en";
            _fallbackToEnglish();
            return;
        }
        _probeQueue = queue;
        _probeIndex = 0;
        _tryCurrentProbe();
    }

    function useLocale(localeTag, fileUrl) {
        _probeQueue = [];
        _resolvedLocale = localeTag || "en";
        _selectTranslationFile(fileUrl);
        log.info(`I18n: Using locale '${localeTag}' from ${fileUrl}`);
        _pickCommonTranslation();
        localeApplied();
    }

    function _selectTranslationFile(fileUrl) {
        if (_useNativeCatalog) {
            if (!fileUrl || String(fileUrl) === "") {
                Quickshell.clearTranslationCatalog("app");
                translationsLoaded = false;
                _revision++;
                return;
            }
            const count = Quickshell.loadTranslationCatalog("app", fileUrl);
            if (count >= 0) {
                translationsLoaded = true;
                _revision++;
                log.info(`I18n: Loaded translations for '${_resolvedLocale}' (${count} contexts)`);
            } else {
                Quickshell.clearTranslationCatalog("app");
                translationsLoaded = false;
                _revision++;
            }
            return;
        }
        const previousPath = String(_selectedPath);
        _selectedPath = fileUrl;
        if (translationsLoaded && String(_selectedPath) === previousPath)
            return;
        translationsLoaded = false;
        I18nStore.setApp(null);
        _revision++;
    }

    function _fallbackToEnglish() {
        _probeQueue = [];
        _resolvedLocale = "en";
        _selectedPath = "";
        translationsLoaded = false;
        if (_useNativeCatalog)
            Quickshell.clearTranslationCatalog("app");
        else
            I18nStore.setApp(null);
        _revision++;
        _pickCommonTranslation();
        localeApplied();
    }

    function localeCandidates() {
        return _candidates;
    }

    function registerPluginTranslations(pluginId, table) {
        if (!pluginId || !table)
            return;
        I18nStore.setPlugin(pluginId, table);
        _revision++;
    }

    function unregisterPluginTranslations(pluginId) {
        if (!(pluginId in I18nStore.pluginTables))
            return;
        I18nStore.removePlugin(pluginId);
        _revision++;
    }

    function _tryCurrentCommonProbe() {
        if (_useNativeCatalog) {
            for (let i = _commonProbeIndex; i < _commonProbeQueue.length; i++) {
                const cand = _commonProbeQueue[i];
                if (!cand)
                    continue;
                const url = commonTranslationsFolder + "/" + cand + ".json";
                const count = Quickshell.loadTranslationCatalog("common", url);
                if (count >= 0) {
                    _commonProbeQueue = [];
                    _commonSelectedPath = "";
                    commonTranslationsLoaded = true;
                    _revision++;
                    log.info(`I18n: Loaded DCommon translations (${count} contexts)`);
                    return;
                }
            }
            _commonProbeQueue = [];
            _commonSelectedPath = "";
            Quickshell.clearTranslationCatalog("common");
            commonTranslationsLoaded = false;
            _revision++;
            return;
        }
        const cand = _commonProbeQueue[_commonProbeIndex];
        if (!cand) {
            _commonSelectedPath = "";
            I18nStore.setCommon(null);
            commonTranslationsLoaded = false;
            _revision++;
            return;
        }
        _commonSelectedPath = commonTranslationsFolder + "/" + cand + ".json";
    }

    function _pickCommonTranslation() {
        const tag = _resolvedLocale || "en";
        const candidates = _dedupeCandidates([tag, tag.replace("_", "-"), tag.split(/[_-]/)[0]]);
        if (candidates.length === 0) {
            _commonProbeQueue = [];
            _commonSelectedPath = "";
            if (_useNativeCatalog)
                Quickshell.clearTranslationCatalog("common");
            else
                I18nStore.setCommon(null);
            commonTranslationsLoaded = false;
            _revision++;
            return;
        }
        _commonProbeQueue = candidates;
        _commonProbeIndex = 0;
        _tryCurrentCommonProbe();
    }

    // isRealContext is consumed by translations/extract_translations.py only:
    // pass a literal `true` (same line) to give (term, context) its own POEditor
    // translation slot. Lookup ignores it -- a real context exists as a bucket
    // in the export, a comment-only context does not.
    function tr(term, context, isRealContext) {
        void _revision;
        if (_useNativeCatalog) {
            const ctx = context || "";
            if (translationsLoaded) {
                const appExact = Quickshell.lookupTranslation("app", term, ctx);
                if (appExact)
                    return appExact;
            }
            if (commonTranslationsLoaded) {
                const commonExact = Quickshell.lookupTranslation("common", term, ctx);
                if (commonExact)
                    return commonExact;
            }
            if (translationsLoaded) {
                const appAny = Quickshell.lookupTranslationAny("app", term);
                if (appAny)
                    return appAny;
            }
            if (commonTranslationsLoaded) {
                const commonAny = Quickshell.lookupTranslationAny("common", term);
                if (commonAny)
                    return commonAny;
            }
            return term;
        }
        const app = translationsLoaded ? I18nStore.appTable : null;
        const appExact = I18nStore.exact(app, term, context);
        if (appExact)
            return appExact;
        const common = commonTranslationsLoaded ? I18nStore.commonTable : null;
        return I18nStore.exact(common, term, context) || I18nStore.anyContext("app", app, term) || I18nStore.anyContext("common", common, term) || term;
    }

    function trFor(pluginId, term, context, isRealContext) {
        void _revision;
        const table = I18nStore.pluginTables[pluginId];
        if (table) {
            const hit = I18nStore.lookup("plugin:" + pluginId, table, term, context);
            if (hit)
                return hit;
        }
        return tr(term, context);
    }

    function commandFailed(command, exitCode) {
        return I18n.tr("Failed: %1", "error status, %1 is an error message or the command that failed").arg(command) + " " + I18n.tr("(exit %1)", "process exit code").arg(exitCode);
    }

    function duration(seconds) {
        if (seconds < 1)
            return I18n.tr("%1 ms", "duration in milliseconds, %1 is a number").arg(Math.round(seconds * 1000));
        const units = [[86400, I18n.tr("%1 day", "duration, singular, %1 is 1"), I18n.tr("%1 days", "duration, plural, %1 is a number"), I18n.tr("%1 days", "duration, 2 to 4 form (2, 3, 4, 22, 23, ...) for languages that need one, %1 is a number; leave empty to reuse the plural", true)], [3600, I18n.tr("%1 hour", "duration, singular, %1 is 1"), I18n.tr("%1 hours", "duration, plural, %1 is a number"), I18n.tr("%1 hours", "duration, 2 to 4 form (2, 3, 4, 22, 23, ...) for languages that need one, %1 is a number; leave empty to reuse the plural", true)], [60, I18n.tr("%1 minute", "duration, singular, %1 is 1"), I18n.tr("%1 minutes", "duration, plural, %1 is a number"), I18n.tr("%1 minutes", "duration, 2 to 4 form (2, 3, 4, 22, 23, ...) for languages that need one, %1 is a number; leave empty to reuse the plural", true)], [1, I18n.tr("%1 second", "duration, singular, %1 is 1"), I18n.tr("%1 seconds", "duration, plural, %1 is a number"), I18n.tr("%1 seconds", "duration, 2 to 4 form (2, 3, 4, 22, 23, ...) for languages that need one, %1 is a number; leave empty to reuse the plural", true)]];
        const parts = [];
        let rest = Math.round(seconds);
        for (const unit of units) {
            const count = Math.floor(rest / unit[0]);
            rest -= count * unit[0];
            if (count > 0)
                parts.push(unit[_durationForm(count)].arg(count));
        }
        return parts.join(" ");
    }

    // uk/ru/pl few rule; cs/sk treat 22-24 as plural, no duration here reaches them
    function _durationForm(count) {
        if (count === 1)
            return 1;
        const ones = count % 10;
        const tens = count % 100;
        if (ones >= 2 && ones <= 4 && (tens < 12 || tens > 14))
            return 3;
        return 2;
    }

    function trContext(context, term) {
        void _revision;
        if (_useNativeCatalog) {
            if (translationsLoaded) {
                const hit = Quickshell.lookupTranslation("app", term, context || "");
                if (hit)
                    return hit;
            }
            if (commonTranslationsLoaded) {
                const hit = Quickshell.lookupTranslation("common", term, context || "");
                if (hit)
                    return hit;
            }
            return term;
        }
        if (translationsLoaded && I18nStore.appTable && I18nStore.appTable[context] && I18nStore.appTable[context][term])
            return I18nStore.appTable[context][term];
        if (commonTranslationsLoaded && I18nStore.commonTable && I18nStore.commonTable[context] && I18nStore.commonTable[context][term])
            return I18nStore.commonTable[context][term];
        return term;
    }
}
