var exec = require('cordova/exec');

exports.STATUS_CANCELED = "STATUS_CANCELED";
exports.STATUS_DONE = "STATUS_DONE";
exports.STATUS_ERROR = "STATUS_ERROR";

exports.start = function (callback, sessionUrl, configuration) {
    exec(callback,
        function (err) {
            callback('Uh-oh! Something went wrong: ' + err);
        },
        'Veriff', 'start', [sessionUrl, configuration]);
};
