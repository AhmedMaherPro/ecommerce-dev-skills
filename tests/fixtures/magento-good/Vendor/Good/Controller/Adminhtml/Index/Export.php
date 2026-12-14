<?php
declare(strict_types=1);

namespace Vendor\Good\Controller\Adminhtml\Index;

use Magento\Backend\App\Action;
use Magento\Backend\App\Action\Context;
use Magento\Framework\App\Action\HttpGetActionInterface;
use Magento\Framework\App\ResourceConnection;
use Magento\Framework\Controller\Result\JsonFactory;
use Magento\Framework\Controller\ResultInterface;

class Export extends Action implements HttpGetActionInterface
{
    public const ADMIN_RESOURCE = 'Vendor_Good::export';

    /**
     * @param Context $context
     * @param ResourceConnection $resource
     * @param JsonFactory $jsonFactory
     */
    public function __construct(
        Context $context,
        private readonly ResourceConnection $resource,
        private readonly JsonFactory $jsonFactory
    ) {
        parent::__construct($context);
    }

    /**
     * Return orders for one customer email
     *
     * @return ResultInterface
     */
    public function execute(): ResultInterface
    {
        $connection = $this->resource->getConnection();
        $select = $connection->select()
            ->from($this->resource->getTableName('sales_order'), ['entity_id', 'increment_id'])
            ->where('customer_email = ?', (string)$this->getRequest()->getParam('email'));
        return $this->jsonFactory->create()->setData($connection->fetchAll($select));
    }
}
