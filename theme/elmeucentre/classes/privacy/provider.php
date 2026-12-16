<?php
namespace theme_elmeucentre\privacy;

defined('MOODLE_INTERNAL') || die();

/**
 * El tema no guarda dades personals.
 */
class provider implements \core_privacy\local\metadata\null_provider {
    public static function get_reason(): string {
        return 'privacy:metadata';
    }
}
