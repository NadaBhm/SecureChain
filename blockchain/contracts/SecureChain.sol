
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/access/AccessControl.sol";

contract SecureChain is AccessControl {
    bytes32 public constant MANUFACTURER_ROLE =
        keccak256("MANUFACTURER_ROLE");

    bytes32 public constant SUPPLY_CHAIN_ROLE =
        keccak256("SUPPLY_CHAIN_ROLE");

    struct Product {
        bytes32 metadataHash;
        address manufacturer;
        uint64 registeredAt;
        bool exists;
    }

    struct SupplyEvent {
        bytes32 eventHash;
        address actor;
        uint64 recordedAt;
    }

    mapping(bytes32 => Product) private products;
    mapping(bytes32 => SupplyEvent[]) private histories;

    event ProductRegistered(
        bytes32 indexed productId,
        address indexed manufacturer,
        bytes32 metadataHash
    );

    event SupplyEventAdded(
        bytes32 indexed productId,
        uint256 indexed eventIndex,
        address indexed actor,
        bytes32 eventHash
    );

    constructor(address admin) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(MANUFACTURER_ROLE, admin);
        _grantRole(SUPPLY_CHAIN_ROLE, admin);
    }

    function grantManufacturer(address account)
        external onlyRole(DEFAULT_ADMIN_ROLE)
    {
        grantRole(MANUFACTURER_ROLE, account);
    }

    function grantSupplyChainActor(address account)
        external onlyRole(DEFAULT_ADMIN_ROLE)
    {
        grantRole(SUPPLY_CHAIN_ROLE, account);
    }

    function registerProduct(bytes32 productId, bytes32 metadataHash)
        external onlyRole(MANUFACTURER_ROLE)
    {
        require(!products[productId].exists, "Product exists");
        require(metadataHash != bytes32(0), "Empty hash");

        products[productId] = Product({
            metadataHash: metadataHash,
            manufacturer: msg.sender,
            registeredAt: uint64(block.timestamp),
            exists: true
        });

        emit ProductRegistered(productId, msg.sender, metadataHash);
    }

    function addSupplyEvent(bytes32 productId, bytes32 eventHash)
        external onlyRole(SUPPLY_CHAIN_ROLE)
    {
        require(products[productId].exists, "Unknown product");
        require(eventHash != bytes32(0), "Empty hash");

        histories[productId].push(SupplyEvent({
            eventHash: eventHash,
            actor: msg.sender,
            recordedAt: uint64(block.timestamp)
        }));

        emit SupplyEventAdded(
            productId,
            histories[productId].length - 1,
            msg.sender,
            eventHash
        );
    }

    function getProduct(bytes32 productId)
        external view returns (Product memory)
    {
        require(products[productId].exists, "Unknown product");
        return products[productId];
    }

    function getEventCount(bytes32 productId)
        external view returns (uint256)
    {
        require(products[productId].exists, "Unknown product");
        return histories[productId].length;
    }

    function getSupplyEvent(bytes32 productId, uint256 index)
        external view returns (SupplyEvent memory)
    {
        require(products[productId].exists, "Unknown product");
        return histories[productId][index];
    }
}
