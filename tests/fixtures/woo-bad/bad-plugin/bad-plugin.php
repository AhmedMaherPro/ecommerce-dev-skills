<?php
/**
 * Plugin Name: Bad Plugin
 * WC requires at least: 8.0
 */
add_action( 'rest_api_init', function () {
	register_rest_route( 'bad/v1', '/orders', array(
		'methods'  => 'GET',
		'callback' => 'bad_orders',
	) );
} );
add_action( 'wp_ajax_nopriv_bad_lookup', 'bad_lookup' );
function bad_orders( $request ) {
	global $wpdb;
	$email = $request['email'];
	return $wpdb->get_results( "SELECT * FROM {$wpdb->prefix}posts WHERE post_title = '$email'" );
}
function bad_lookup() {
	echo 'Hello ' . $_GET['name'];
	$order_id = (int) $_POST['order'];
	$total = get_post_meta( $order_id, '_order_total', true );
	$orders = get_posts( array( 'post_type' => 'shop_order' ) );
	wp_remote_get( 'https://api.example.com', array( 'sslverify' => false ) );
}
