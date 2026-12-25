// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, Actor} from "@goodbuild/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

interface PaymentObserver { function onFixturePayment() external; }

contract CallbackDollar is ERC20 {
    PaymentObserver private observer;
    uint256 public callbacks;

    constructor() ERC20("Test Dollar", "TEST") {}
    function mint(address to, uint256 amount) external { _mint(to, amount); }
    function observe(PaymentObserver next) external { observer = next; }

    function _update(address from, address to, uint256 amount) internal override {
        super._update(from, to, amount);
        PaymentObserver next = observer;
        if (address(next) != address(0)) {
            delete observer;
            ++callbacks;
            next.onFixturePayment();
        }
    }
}

import {AkaraCard503a} from "../AkaraCard503a.sol";

contract AkaraCard503aTest is Test, PaymentObserver {
    CallbackDollar private gd;
    AkaraCard503a private app;
    Actor private guest;
    Actor private another;
    bool private nestedBlocked;

    function setUp() public {
        gd = new CallbackDollar();
        app = new AkaraCard503a(gd, address(this));
        guest = newActor();
        another = newActor();
        gd.mint(address(this), 10000 ether);
        gd.mint(address(guest), 10000 ether);
        gd.approve(address(app), 10000 ether);
        
    }

    function testExploitUnauthorizedCall() public {
        app.makeCard("Ada", "Hi", 0, address(7), 100 ether);
        expectRevert(guest, address(app), abi.encodeCall(app.takeBack, (0)), "only the sender takes it back");
        expectRevert(guest, address(app), abi.encodeCall(app.openCard, (0, new bytes(65))), "no link, no gift");
        assertEq(app.held(), 100 ether, "the gift waits");
    }

    function testExploitReentrancy() public {
        gd.observe(this);
        app.makeCard("Ada", "Hi", 0, address(7), 100 ether);
        assertEq(gd.callbacks(), 1, "ERC20 observer ran during payment");
        assertTrue(nestedBlocked, "the nested operation was blocked");
        assertEq(app.held(), 100 ether, "one gift held");
    }

    function onFixturePayment() external {
        require(msg.sender == address(gd));
        try app.makeCard("Ada", "Hi", 0, address(7), 100 ether) {} catch { nestedBlocked = true; }
    }

    function testOwnerIsTheWalletPassedIn() public {
        assertEq(app.publisher(), address(this), "the wallet passed in is the publisher");
    }

    
}
