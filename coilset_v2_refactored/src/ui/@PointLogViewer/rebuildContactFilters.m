function rebuildContactFilters(app, eventList)
    contact = app.eventIndices(eventList, {'contact_', 'kernel_contact_cycle'});
    app.ContactEventIndices = contact;
    app.setFilterItems(app.ContactCycleSelector, ...
        app.uniqueEventNumbers(eventList(contact), {'Cycle', 'ContactCycle'}), 'Tutti');
    app.setTypeFilterItems(app.ContactTypeSelector, eventList(contact));
end
