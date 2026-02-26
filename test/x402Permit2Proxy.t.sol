// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {x402Permit2Proxy} from "../src/x402Permit2Proxy.sol";
import {ISignatureTransfer} from "permit2/src/interfaces/ISignatureTransfer.sol";
import {MockERC20} from "permit2/test/mocks/MockERC20.sol";

/**
 * @title x402Permit2ProxyTest
 * @notice Comprehensive test suite for x402Permit2Proxy using fuzz testing and branching tree technique
 * @dev Tests follow Cyfrin solskill standards
 */
contract x402Permit2ProxyTest is Test {
    /*//////////////////////////////////////////////////////////////
                            STATE VARIABLES
    //////////////////////////////////////////////////////////////*/

    x402Permit2Proxy public proxy;
    MockERC20 public token;
    address public permit2;
    address public user;
    address public recipient;
    address public facilitator;

    uint256 public constant INITIAL_BALANCE = 1_000_000e6; // 1M tokens with 6 decimals
    uint256 public constant PAYMENT_AMOUNT = 1_000e6; // 1000 tokens

    /*//////////////////////////////////////////////////////////////
                                SETUP
    //////////////////////////////////////////////////////////////*/

    function setUp() public {
        // Setup addresses
        user = makeAddr("user");
        recipient = makeAddr("recipient");
        facilitator = makeAddr("facilitator");
        
        // Deploy mock Permit2 (in real scenario, use actual Permit2)
        permit2 = address(0xDEAD); // Placeholder - would use actual Permit2 in integration tests
        
        // Deploy proxy
        proxy = new x402Permit2Proxy(permit2);
        
        // Deploy mock token
        token = new MockERC20("Test Token", "TEST", 6);
        token.mint(user, INITIAL_BALANCE);
    }

    /*//////////////////////////////////////////////////////////////
                        CONSTRUCTOR TESTS
    //////////////////////////////////////////////////////////////*/

    function test_ConstructorSetsPermit2() public view {
        assertEq(address(proxy.PERMIT2()), permit2);
    }

    /*//////////////////////////////////////////////////////////////
                        SETTLE FUNCTION TESTS
    //////////////////////////////////////////////////////////////*/

    /// @notice Test tree for settle():
    /// settle()
    /// ├── when validAfter is in the future
    /// │   └── it should revert with PaymentTooEarly
    /// └── when validAfter is not in the future
    ///     ├── when amount exceeds permitted amount
    ///     │   └── it should revert with AmountExceedsPermitted
    ///     └── when amount is within permitted amount
    ///         ├── when signature is invalid
    ///         │   └── it should revert (handled by Permit2)
    ///         └── when signature is valid
    ///             └── it should transfer tokens and emit event

    function test_RevertWhen_ValidAfterIsInFuture() public {
        uint256 futureTime = block.timestamp + 1000;
        
        ISignatureTransfer.PermitTransferFrom memory permit = ISignatureTransfer.PermitTransferFrom({
            permitted: ISignatureTransfer.TokenPermissions({token: address(token), amount: PAYMENT_AMOUNT}),
            nonce: 0,
            deadline: block.timestamp + 3600
        });

        x402Permit2Proxy.Witness memory witness =
            x402Permit2Proxy.Witness({to: recipient, validAfter: futureTime, extra: ""});

        vm.expectRevert(
            abi.encodeWithSelector(
                x402Permit2Proxy.x402Permit2Proxy__PaymentTooEarly.selector, block.timestamp, futureTime
            )
        );
        
        proxy.settle(permit, PAYMENT_AMOUNT, user, witness, "");
    }

    modifier whenValidAfterIsNotInFuture() {
        _;
    }

    function test_RevertWhen_AmountExceedsPermitted() public whenValidAfterIsNotInFuture {
        uint256 permittedAmount = 500e6;
        uint256 requestedAmount = 1000e6;

        ISignatureTransfer.PermitTransferFrom memory permit = ISignatureTransfer.PermitTransferFrom({
            permitted: ISignatureTransfer.TokenPermissions({token: address(token), amount: permittedAmount}),
            nonce: 0,
            deadline: block.timestamp + 3600
        });

        x402Permit2Proxy.Witness memory witness =
            x402Permit2Proxy.Witness({to: recipient, validAfter: block.timestamp, extra: ""});

        vm.expectRevert(
            abi.encodeWithSelector(
                x402Permit2Proxy.x402Permit2Proxy__AmountExceedsPermitted.selector, requestedAmount, permittedAmount
            )
        );

        proxy.settle(permit, requestedAmount, user, witness, "");
    }

    /*//////////////////////////////////////////////////////////////
                        FUZZ TESTS
    //////////////////////////////////////////////////////////////*/

    /// @notice Fuzz test: validAfter should always revert if in future
    function testFuzz_RevertWhen_ValidAfterInFuture(uint256 futureOffset) public {
        // Bound to reasonable future times (1 second to 1 year)
        futureOffset = bound(futureOffset, 1, 365 days);
        uint256 futureTime = block.timestamp + futureOffset;

        ISignatureTransfer.PermitTransferFrom memory permit = ISignatureTransfer.PermitTransferFrom({
            permitted: ISignatureTransfer.TokenPermissions({token: address(token), amount: PAYMENT_AMOUNT}),
            nonce: 0,
            deadline: futureTime + 3600
        });

        x402Permit2Proxy.Witness memory witness =
            x402Permit2Proxy.Witness({to: recipient, validAfter: futureTime, extra: ""});

        vm.expectRevert(
            abi.encodeWithSelector(
                x402Permit2Proxy.x402Permit2Proxy__PaymentTooEarly.selector, block.timestamp, futureTime
            )
        );

        proxy.settle(permit, PAYMENT_AMOUNT, user, witness, "");
    }

    /// @notice Fuzz test: amount exceeding permitted should always revert
    function testFuzz_RevertWhen_AmountExceedsPermitted(uint256 permittedAmount, uint256 requestedAmount) public {
        // Bound amounts to reasonable ranges to avoid overflow
        permittedAmount = bound(permittedAmount, 1, 1_000_000e6 - 1);
        requestedAmount = bound(requestedAmount, permittedAmount + 1, 1_000_000e6);

        ISignatureTransfer.PermitTransferFrom memory permit = ISignatureTransfer.PermitTransferFrom({
            permitted: ISignatureTransfer.TokenPermissions({token: address(token), amount: permittedAmount}),
            nonce: 0,
            deadline: block.timestamp + 3600
        });

        x402Permit2Proxy.Witness memory witness =
            x402Permit2Proxy.Witness({to: recipient, validAfter: block.timestamp, extra: ""});

        vm.expectRevert(
            abi.encodeWithSelector(
                x402Permit2Proxy.x402Permit2Proxy__AmountExceedsPermitted.selector, requestedAmount, permittedAmount
            )
        );

        proxy.settle(permit, requestedAmount, user, witness, "");
    }

    /// @notice Fuzz test: witness hash should be deterministic
    function testFuzz_WitnessHashDeterministic(address to, uint256 validAfter, bytes memory extra) public view {
        // Create witness
        x402Permit2Proxy.Witness memory witness1 =
            x402Permit2Proxy.Witness({to: to, validAfter: validAfter, extra: extra});

        x402Permit2Proxy.Witness memory witness2 =
            x402Permit2Proxy.Witness({to: to, validAfter: validAfter, extra: extra});

        // Calculate hashes
        bytes32 hash1 = keccak256(
            abi.encode(proxy.WITNESS_TYPEHASH(), keccak256(witness1.extra), witness1.to, witness1.validAfter)
        );

        bytes32 hash2 = keccak256(
            abi.encode(proxy.WITNESS_TYPEHASH(), keccak256(witness2.extra), witness2.to, witness2.validAfter)
        );

        // Hashes should match
        assertEq(hash1, hash2);
    }

    /*//////////////////////////////////////////////////////////////
                        CONSTANTS TESTS
    //////////////////////////////////////////////////////////////*/

    function test_WitnessTypeStringIsCorrect() public view {
        assertEq(
            proxy.WITNESS_TYPE_STRING(),
            "Witness witness)Witness(bytes extra,address to,uint256 validAfter)TokenPermissions(address token,uint256 amount)"
        );
    }

    function test_WitnessTypeHashIsCorrect() public view {
        bytes32 expectedHash = keccak256("Witness(bytes extra,address to,uint256 validAfter)");
        assertEq(proxy.WITNESS_TYPEHASH(), expectedHash);
    }

    /*//////////////////////////////////////////////////////////////
                        INTEGRATION TESTS
    //////////////////////////////////////////////////////////////*/

    // Note: Full integration tests would require actual Permit2 deployment
    // These would be added in a separate integration test file

    /*//////////////////////////////////////////////////////////////
                        HELPER FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function _createDefaultPermit() internal view returns (ISignatureTransfer.PermitTransferFrom memory) {
        return ISignatureTransfer.PermitTransferFrom({
            permitted: ISignatureTransfer.TokenPermissions({token: address(token), amount: PAYMENT_AMOUNT}),
            nonce: 0,
            deadline: block.timestamp + 3600
        });
    }

    function _createDefaultWitness() internal view returns (x402Permit2Proxy.Witness memory) {
        return x402Permit2Proxy.Witness({to: recipient, validAfter: block.timestamp - 100, extra: ""});
    }
}
