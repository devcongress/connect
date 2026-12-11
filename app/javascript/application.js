// Entry point for the build script in your package.json
import "./lib/vendor_globals"
import "@hotwired/turbo-rails"
import "./controllers"
import { application } from "./controllers/application"

// Expose the running application for debugging.
window.Stimulus = application
