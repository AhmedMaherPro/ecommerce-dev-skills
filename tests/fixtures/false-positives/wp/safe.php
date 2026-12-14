<?php
global $wpdb;
$count = $wpdb->get_var( "SELECT COUNT(key_id) FROM {$wpdb->prefix}woocommerce_api_keys" );
$rows = $wpdb->get_results( $wpdb->prepare( "SELECT * FROM {$wpdb->posts} WHERE ID = %d", $id ) );
/**
 * Example:
 *     register_rest_route( 'ns', '/x', array( 'callback' => 'cb' ) );
 */
