<?php
/**
 * Plugin Name: Good Plugin
 * Requires Plugins: woocommerce
 * WC requires at least: 8.0
 *
 * @package GoodPlugin
 */

defined( 'ABSPATH' ) || exit;

add_action(
	'before_woocommerce_init',
	function () {
		if ( class_exists( \Automattic\WooCommerce\Utilities\FeaturesUtil::class ) ) {
			\Automattic\WooCommerce\Utilities\FeaturesUtil::declare_compatibility( 'custom_order_tables', __FILE__, true );
		}
	}
);

add_action(
	'rest_api_init',
	function () {
		register_rest_route(
			'good/v1',
			'/orders/(?P<id>\d+)',
			array(
				'methods'             => 'GET',
				'callback'            => 'good_plugin_order_total',
				'permission_callback' => function () {
					return current_user_can( 'manage_woocommerce' );
				},
			)
		);
	}
);

/**
 * Return one order total.
 *
 * @param WP_REST_Request $request Request.
 * @return array
 */
function good_plugin_order_total( $request ) {
	$order = wc_get_order( absint( $request['id'] ) );
	return array( 'total' => $order ? $order->get_total() : null );
}
