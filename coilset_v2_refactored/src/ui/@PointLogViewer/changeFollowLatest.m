function changeFollowLatest(app, follow)
    app.FollowLatest = logical(follow);
    if follow && ~isempty(app.Manifest.Entries)
        app.selectPoint(numel(app.Manifest.Entries));
    end
end
