<?php
$patterns = ['eval() of a string' => '/\beval\s*\(/'];
$help = "Look for eval(, base64_decode( or system( calls in your files.";
$label = __( 'File system (default)', 'x' );
$attribute_id = isset( $_GET['delete'] ) ? absint( $_GET['delete'] ) : 0;
$join = "`{$table}`.id = `{$alias}`.order_id";
