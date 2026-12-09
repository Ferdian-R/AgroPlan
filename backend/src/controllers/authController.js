// Compatibility exports for the original route module; implementation lives
// in the active controller and does not retain the former password bypass.
const controller = require('./apiController');
exports.register = controller.register;
exports.login = controller.login;
exports.getProfile = controller.profile;
