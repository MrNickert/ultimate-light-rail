-- GUI contexts do not need construction, lane or terrain modules.
function data()
    return {
        checkLayoutFn = function(capture, params)
            return tonumber((params or {}).ulrDepotMode) == capture.hideFor and "Hidden" or "Enabled"
        end,
    }
end
