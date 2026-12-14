<?php
namespace Drupal\bad_mod\Controller;
class Export {
  public function run() {
    $name = \Drupal::request()->query->get('name');
    $rows = \Drupal::database()->query("SELECT uid FROM users_field_data WHERE name = '" . $name . "'")->fetchAll();
    return ['#markup' => $name];
  }
}
