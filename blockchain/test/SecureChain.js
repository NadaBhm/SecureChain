
import { expect } from "chai";
import { network } from "hardhat";
import { describe, it, beforeEach } from "mocha";

const { ethers } = await network.create();

describe("SecureChain", function () {
  let contract;
  let admin;
  let manufacturer;
  let actor;
  let consumer;

  const productId = ethers.encodeBytes32String("PRODUCT001");

  const metadataHash = ethers.keccak256(
    ethers.toUtf8Bytes("Product information")
  );

  const eventHash = ethers.keccak256(
    ethers.toUtf8Bytes("Product shipped")
  );

  beforeEach(async function () {
    [admin, manufacturer, actor, consumer] =
      await ethers.getSigners();

    contract = await ethers.deployContract("SecureChain", [
      admin.address,
    ]);

    await contract.grantManufacturer(manufacturer.address);
    await contract.grantSupplyChainActor(actor.address);
  });

  it("Should register a product", async function () {
    await expect(
      contract.connect(manufacturer).registerProduct(
        productId,
        metadataHash
      )
    ).to.emit(contract, "ProductRegistered");

    const product = await contract.getProduct(productId);

    expect(product.metadataHash).to.equal(metadataHash);
    expect(product.manufacturer).to.equal(manufacturer.address);
    expect(product.exists).to.equal(true);
  });

  it("Should reject registration by unauthorized users", async function () {
    await expect(
      contract.connect(consumer).registerProduct(
        productId,
        metadataHash
      )
    ).to.revert(ethers);
  });

  it("Should reject duplicate products", async function () {
    await contract.connect(manufacturer).registerProduct(
      productId,
      metadataHash
    );

    await expect(
      contract.connect(manufacturer).registerProduct(
        productId,
        metadataHash
      )
    ).to.revert(ethers);
  });

  it("Should record a supply-chain event", async function () {
    await contract.connect(manufacturer).registerProduct(
      productId,
      metadataHash
    );

    await expect(
      contract.connect(actor).addSupplyEvent(
        productId,
        eventHash
      )
    ).to.emit(contract, "SupplyEventAdded");

    expect(await contract.getEventCount(productId)).to.equal(1);

    const recordedEvent = await contract.getSupplyEvent(
      productId,
      0
    );

    expect(recordedEvent.eventHash).to.equal(eventHash);
    expect(recordedEvent.actor).to.equal(actor.address);
  });

  it("Should reject events from unauthorized users", async function () {
    await contract.connect(manufacturer).registerProduct(productId, metadataHash);
    await expect(
      contract.connect(consumer).addSupplyEvent(productId, eventHash)
    ).to.revert(ethers);
  });

  it("Should reject events for unknown products", async function () {
    await expect(
      contract.connect(actor).addSupplyEvent(productId, eventHash)
    ).to.revert(ethers);
  });
});
