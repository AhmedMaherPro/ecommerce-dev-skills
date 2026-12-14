<?php
namespace Opencart\Catalog\Model\Extension\Badmod;
class Badmod extends \Opencart\System\Engine\Model {
	public function get() {
		return $this->db->query("SELECT * FROM `" . DB_PREFIX . "order` WHERE order_id = '" . $this->request->get['order_id'] . "'");
	}
}
