.pragma library

var appTable = null;
var commonTable = null;
var pluginTables = {};
var termIndexes = {};

function setApp(table) {
    appTable = table || null;
    delete termIndexes["app"];
}

function setCommon(table) {
    commonTable = table || null;
    delete termIndexes["common"];
}

function setPlugin(pluginId, table) {
    pluginTables[pluginId] = table;
    delete termIndexes["plugin:" + pluginId];
}

function removePlugin(pluginId) {
    delete pluginTables[pluginId];
    delete termIndexes["plugin:" + pluginId];
}

function _termIndex(catalog, table) {
    const cached = termIndexes[catalog];
    if (cached)
        return cached;
    const index = {};
    for (const c in table) {
        const bucket = table[c];
        if (!bucket)
            continue;
        for (const term in bucket) {
            if (!index[term] && bucket[term])
                index[term] = bucket[term];
        }
    }
    termIndexes[catalog] = index;
    return index;
}

function exact(table, term, context) {
    if (!table)
        return "";
    if (context && table[context] && table[context][term])
        return table[context][term];
    if (table[term] && table[term][term])
        return table[term][term];
    return "";
}

function anyContext(catalog, table, term) {
    if (!table)
        return "";
    return _termIndex(catalog, table)[term] || "";
}

function lookup(catalog, table, term, context) {
    return exact(table, term, context) || anyContext(catalog, table, term);
}
