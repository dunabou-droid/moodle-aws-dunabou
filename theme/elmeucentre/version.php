<?php
defined('MOODLE_INTERNAL') || die();

$plugin->component = 'theme_elmeucentre';
$plugin->version   = 2026121500;      // AAAAMMDDXX
$plugin->requires  = 2025041400;      // Moodle 5.0 o posterior (provat a 5.3)
$plugin->maturity  = MATURITY_STABLE;
$plugin->release   = '1.0';
$plugin->dependencies = [
    'theme_boost' => ANY_VERSION,
];
