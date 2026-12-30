function data()
    local script = "mrnickert_ultimate_metro::/depot.script@"
    local description = {
        name = _("ULR_DEPOT_NAME"),
        description = _("ULR_DEPOT_DESCRIPTION"),
        icon = "mrnickert_ultimate_metro::/depot.tga",
        previewIcon = "mrnickert_ultimate_metro::/depot_preview.tga",
        attributes = { cost = {360000, 960000}, maintenanceCost = {60000, 160000} },
    }
    local layer = {
        fileName = "::/gui/construction/construction_desc_layers.script@configureDefaultLayerFn",
        params = {heightmapContours = true},
    }
    local function button(key, label, values, default, hideFor)
        local row = {
            key = key, name = label, values = values, defaultIndex = default,
            uiType = "Button", displayMode = "Horizontal", postConstructionModifiable = true,
        }
        if hideFor then
            row.checkEnabledScript = {
                fileName = "mrnickert_ultimate_metro::/depot_options.script@checkLayoutFn",
                params = {hideFor = hideFor},
            }
        end
        return row
    end
    return {
        namePrefix = _("ULR_DEPOT_PREFIX"),
        subConstructionNamePrefix = "{constructionName}",
        description = description,
        availability = {yearFrom = 1940, yearTo = 0},
        configureLayerScript = layer,
        params = {
            button("ulrDepotMode", _("ULR_DEPOT_MODE"), {_("ULR_DEPOT_COMBINED"), _("ULR_DEPOT_TRAM"), _("ULR_DEPOT_RAIL")}, 1),
            button("ulrTramSidings", _("ULR_DEPOT_TRAM_SIDINGS"), {"0", "1", "2"}, 3, 3),
            button("ulrRailSidings", _("ULR_DEPOT_RAIL_SIDINGS"), {"0", "1", "2"}, 3, 2),
            button("ulrRailPower", _("ULR_DEPOT_POWER"), {_("ULR_DEPOT_OVERHEAD"), _("ULR_DEPOT_THIRD")}, 1, 2),
            button("ulrRearRoad", _("ULR_DEPOT_REAR"), {_("ULR_DEPOT_OFF"), _("ULR_DEPOT_ON")}, 1),
        },
        createTemplateScript = {fileName = script .. "createTemplateFn", params = {}},
        updateScript = {fileName = script .. "updateFn", params = {}},
        constructionTemplates = {{
            type = "DYNAMIC",
            description = description,
            availability = {yearFrom = 1940, yearTo = 0},
            configureLayerScript = layer,
            menuCategory = {categories = {{category = "rail_buildings", order = 5050}}},
            data = {params = {}},
        }},
    }
end
