<?php
namespace Bad\Plugin;
class Service {
    public function find($connection, $request): array {
        return $connection->fetchAllAssociative("SELECT id FROM product WHERE product_number = '" . $request->get('term') . "'");
    }
}
