<?php
defined('MOODLE_INTERNAL') || die();

/**
 * SCSS principal: el de Boost + els estils propis del centre (scss/post.scss).
 */
function theme_elmeucentre_get_main_scss_content($theme) {
    global $CFG;
    require_once($CFG->dirroot . '/theme/boost/lib.php');

    $scss = theme_boost_get_main_scss_content($theme);
    $scss .= "\n" . file_get_contents(__DIR__ . '/scss/post.scss');
    return $scss;
}

/**
 * Variables SCSS que s'apliquen ABANS de compilar Bootstrap:
 * aquí es defineix el color de marca del centre.
 */
function theme_elmeucentre_get_pre_scss($theme) {
    $scss  = '$primary: #1B5E8C;' . "\n";            // blau del centre
    $scss .= '$elmeucentre-accent: #F2A900;' . "\n";  // groc d'accent
    return $scss;
}
