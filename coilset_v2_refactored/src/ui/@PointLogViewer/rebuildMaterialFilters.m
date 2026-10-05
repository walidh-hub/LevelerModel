function rebuildMaterialFilters(app, eventList)
    material = app.eventIndices(eventList, {'material_', 'unload_'});
    app.MaterialEventIndices = material;
    app.setFilterItems(app.MaterialStationSelector, ...
        app.uniqueEventNumbers(eventList(material), {'Station', 'StationIndex'}), 'Tutte');
    app.setFilterItems(app.MaterialFiberSelector, ...
        app.uniqueFibers(eventList(material)), 'Tutte');
    app.setTypeFilterItems(app.MaterialTypeSelector, eventList(material));
end
