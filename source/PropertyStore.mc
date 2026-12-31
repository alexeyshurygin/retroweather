import Toybox.Application;

// API 1.4 has only the legacy object store. Keep it out of newer binaries.
(:legacy)
module PropertyStore {
    function read(key) { return Application.getApp().getProperty(key); }
    function load(key) { return read(key); }
    function write(key, value) { Application.getApp().setProperty(key, value); }
    function setSetting(key, value) { write(key, value); }
}

(:modern)
module PropertyStore {
    function read(key) { return Application.Properties.getValue(key); }
    function load(key) { return Application.Storage.getValue(key); }
    function write(key, value) { Application.Storage.setValue(key, value); }
    function setSetting(key, value) { Application.Properties.setValue(key, value); }
}
