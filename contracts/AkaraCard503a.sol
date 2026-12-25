// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {GoodBuildContext} from "./goodbuild/GoodBuildContext.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

error AlreadySetUp();
error NotForThisWallet();
error CheckTheDetails();
error NotOpenRightNow();
error AlreadyDone();
error NothingToCollect();

abstract contract StudioApp is ReentrancyGuard, GoodBuildContext {
    using SafeERC20 for IERC20;

    IERC20 public immutable gd;
    /// The person this app belongs to: their own wallet, passed in, because GoodBuild's daily contract deploys it.
    address public publisher;
    /// G$ this app holds for people. Never more than its balance.
    uint256 public held;

    event MoneyIn(address indexed from, uint256 amount);
    event MoneyOut(address indexed to, uint256 amount);

    constructor(IERC20 gd_, address publisher_) {
        gd = gd_;
        if (publisher_ != address(0)) _start(publisher_);
    }

    /// Runs only while a pointer to the master is being created: a contract has no code until its creation ends.
    function setUp(address publisher_) external {
        if (address(this).code.length != 0 || publisher_ == address(0)) revert AlreadySetUp();
        _start(publisher_);
    }

    function _start(address publisher_) private {
        publisher = publisher_;
        _begin();
    }

    function _begin() internal virtual {}

    modifier onlyPublisher() {
        if (_msgSender() != publisher) revert NotForThisWallet();
        _;
    }

    function _take(uint256 amount) internal {
        if (amount == 0) revert CheckTheDetails();
        held += amount;
        emit MoneyIn(_msgSender(), amount);
        gd.safeTransferFrom(_msgSender(), address(this), amount);
    }

    function _give(address to, uint256 amount) internal {
        if (amount == 0) return;
        held -= amount;
        emit MoneyOut(to, amount);
        gd.safeTransfer(to, amount);
    }

    function _words(string calldata text) internal pure {
        if (bytes(text).length == 0 || bytes(text).length > 96) revert CheckTheDetails();
    }

    /// Longer writing: a page, a pitch, a message.
    function _long(string calldata text) internal pure {
        if (bytes(text).length == 0 || bytes(text).length > 280) revert CheckTheDetails();
    }

    /// Which records a page holds, newest first: the place after its newest one, and how many it has.
    function _page(uint256 count, uint256 back, uint256 size) internal pure returns (uint256 top, uint256 shown) {
        top = back > count / size ? 0 : count - back * size;
        shown = _min(top, size);
    }

    function _pages(uint256 count, uint256 size) internal pure returns (uint256) { return count == 0 ? 1 : (count + size - 1) / size; }

    function _min(uint256 a, uint256 b) internal pure returns (uint256) {
        return a < b ? a : b;
    }
}

contract AkaraCard503a is StudioApp {
    constructor(IERC20 gd_, address publisher_) StudioApp(gd_, publisher_) {}

    struct Card { uint256 id; address from; string name; string message; uint8 design; uint256 amount; address key; uint256 made; address openedBy; uint8 state; }
    struct Look { uint256 time; uint256 pages; uint256 made; uint256 opened; uint256 given; Card[] sent; }

    uint256 public opened;
    uint256 public given;
    Card[] private cards;
    mapping(address => uint256[]) private sentBy;

    /// key is made on the sender's phone for this one card. Its secret half travels only in the link.
    function makeCard(string calldata name, string calldata message, uint8 design, address key, uint256 amount) external nonReentrant {
        _words(name);
        _long(message);
        if (design > 3 || key == address(0)) revert CheckTheDetails();
        Card storage card = cards.push();
        card.id = cards.length - 1;
        card.from = _msgSender();
        (card.name, card.message, card.design, card.key) = (name, message, design, key);
        (card.amount, card.made) = (amount, block.timestamp);
        sentBy[_msgSender()].push(card.id);
        _take(amount);
    }

    /// What the link's secret signs. It names the person opening the card, so nobody can copy it and send the gift elsewhere.
    function openingHash(uint256 id, address who) public view returns (bytes32) { return keccak256(abi.encode(block.chainid, address(this), id, who)); }

    function openCard(uint256 id, bytes calldata signature) external nonReentrant {
        if (id >= cards.length || cards[id].state != 0) revert AlreadyDone();
        Card storage card = cards[id];
        if (ECDSA.recover(MessageHashUtils.toEthSignedMessageHash(openingHash(id, _msgSender())), signature) != card.key) revert NotForThisWallet();
        (card.state, card.openedBy) = (1, _msgSender());
        ++opened;
        given += card.amount;
        _give(_msgSender(), card.amount);
    }

    function takeBack(uint256 id) external nonReentrant {
        if (id >= cards.length || cards[id].from != _msgSender()) revert NotForThisWallet();
        Card storage card = cards[id];
        if (card.state != 0) revert AlreadyDone();
        if (block.timestamp < card.made + 30 days) revert NotOpenRightNow();
        card.state = 2;
        _give(card.from, card.amount);
    }

    function cardOf(uint256 id) external view returns (Card memory) { return cards[id]; }

    function look(address user, uint256 back) external view returns (Look memory v) {
        uint256[] storage mine = sentBy[user];
        (uint256 top, uint256 size) = _page(mine.length, back, 12);
        v = Look(block.timestamp, _pages(mine.length, 12), cards.length, opened, given, new Card[](size));
        for (uint256 i; i < size; ++i) v.sent[i] = cards[mine[top - 1 - i]];
    }
}
