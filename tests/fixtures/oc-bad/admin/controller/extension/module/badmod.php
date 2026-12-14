<?php
namespace Opencart\Admin\Controller\Extension\Badmod\Module;
class Badmod extends \Opencart\System\Engine\Controller {
	public function save(): void {
		$this->load->model('setting/setting');
		$this->model_setting_setting->editSetting('module_badmod', $this->request->post);
	}
}
