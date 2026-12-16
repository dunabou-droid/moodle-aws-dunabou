<?php
// Tema fill de Boost per a l'Institut Serra Blava.
defined('MOODLE_INTERNAL') || die();

$THEME->name = 'elmeucentre';
$THEME->parents = ['boost'];          // hereta de Boost
$THEME->sheets = [];
$THEME->editor_sheets = [];
$THEME->rendererfactory = 'theme_overridden_renderer_factory';
$THEME->requiredblocks = '';
$THEME->haseditswitch = true;
$THEME->usescourseindex = true;

// L'SCSS es compila amb les funcions de lib.php.
$THEME->scss = function($theme) {
    return theme_elmeucentre_get_main_scss_content($theme);
};
$THEME->prescsscallback = 'theme_elmeucentre_get_pre_scss';
