// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {x402Permit2Proxy} from "../src/x402Permit2Proxy.sol";
import {ISignatureTransfer} from "permit2/src/interfaces/ISignatureTransfer.sol";
import {MockERC20} from "permit2/test/mocks/MockERC20.sol";
import {DeployPermit2} from "permit2/test/utils/DeployPermit2.sol";

/**
 * @title x402Permit2ProxyIntegrationTest
 * @notice Integration tests using real Permit2 contract with EIP-712 signatures
 * @dev These tests demonstrate full end-to-end payment flows
 */
contract x402Permit2ProxyIntegrationTest is Test, DeployPermit2 {
    /*//////////////////////////////////////////////////////////////
                            STATE VARIABLES
    //////////////////////////////////////////////////////////////*/

    x402Permit2Proxy public proxy;
    MockERC20 public token;
    ISignatureTransfer public permit2Contract;
    
    address public user;
    uint256 public userPrivateKey;
    address public recipient;
    address public facilitator;

    uint256 public constant INITIAL_BALANCE = 1_000_000e6;
    uint256 public constant PAYMENT_AMOUNT = 1_000e6;

    // EIP-712 Domain
    bytes32 public domainSeparator;
    
    /*//////////////////////////////////////////////////////////////
                                SETUP
    //////////////////////////////////////////////////////////////*/

    function setUp() public {
        // Create test accounts
        userPrivateKey = 0xA11CE;
        user = vm.addr(userPrivateKey);
        recipient = makeAddr("recipient");
        facilitator = makeAddr("facilitator");

        // Deploy real Permit2 contract
        address permit2Address = deployPermit2();
        permit2Contract = ISignatureTransfer(permit2Address);

        // Deploy proxy
        proxy = new x402Permit2Proxy(permit2Address);

        // Deploy and setup token
        token = new MockERC20("Test USDC", "USDC", 6);
        token.mint(user, INITIAL_BALANCE);

        // User approves Permit2 to spend tokens
        vm.prank(user);
        token.approve(permit2Address, type(uint256).max);

        // Get Permit2 domain separator
        domainSeparator = permit2Contract.DOMAIN_SEPARATOR();
    }

    /*//////////////////////////////////////////////////////////////
                        INTEGRATION TESTS
    //////////////////////////////////////////////////////////////*/

    /// @notice Test complete payment flow with valid signature
    function test_Integration_SuccessfulPayment() public {
        uint256 nonce = 0;
        uint256 deadline = block.timestamp + 1 hours;

        // Create permit
        ISignatureTransfer.PermitTransferFrom memory permit = ISignatureTransfer.PermitTransferFrom({
            permitted: ISignatureTransfer.TokenPermissions({
                token: address(token),
                amount: PAYMENT_AMOUNT
            }),
            nonce: nonce,
            deadline: deadline
        });

        // Create witness
        x402Permit2Proxy.Witness memory witness = x402Permit2Proxy.Witness({
            to: recipient,
            validAfter: block.timestamp,
            extra: ""
        });

        // Sign the permit with witness
        bytes memory signature = _signPermitWitness(permit, witness, userPrivateKey);

        // Record balances before
        uint256 userBalanceBefore = token.balanceOf(user);
        uint256 recipientBalanceBefore = token.balanceOf(recipient);

        // Execute settlement as facilitator
        vm.prank(facilitator);
        vm.expectEmit(true, true, false, true);
        emit x402Permit2Proxy.x402PermitTransfer(user, recipient, PAYMENT_AMOUNT, address(token));
        
        proxy.settle(permit, PAYMENT_AMOUNT, user, witness, signature);

        // Verify balances
        assertEq(token.balanceOf(user), userBalanceBefore - PAYMENT_AMOUNT, "User balance incorrect");
        assertEq(token.balanceOf(recipient), recipientBalanceBefore + PAYMENT_AMOUNT, "Recipient balance incorrect");
    }

    /// @notice Test that facilitator cannot redirect payment to different address
    function test_Integration_RevertWhen_FacilitatorTriesToRedirect() public {
        uint256 nonce = 0;
        uint256 deadline = block.timestamp + 1 hours;

        // User signs for payment to recipient
        ISignatureTransfer.PermitTransferFrom memory permit = ISignatureTransfer.PermitTransferFrom({
            permitted: ISignatureTransfer.TokenPermissions({
                token: address(token),
                amount: PAYMENT_AMOUNT
            }),
            nonce: nonce,
            deadline: deadline
        });

        x402Permit2Proxy.Witness memory witnessOriginal = x402Permit2Proxy.Witness({
            to: recipient,
            validAfter: block.timestamp,
            extra: ""
        });

        bytes memory signature = _signPermitWitness(permit, witnessOriginal, userPrivateKey);

        // Malicious facilitator tries to redirect to their own address
        address maliciousRecipient = facilitator;
        x402Permit2Proxy.Witness memory witnessMalicious = x402Permit2Proxy.Witness({
            to: maliciousRecipient,
            validAfter: block.timestamp,
            extra: ""
        });

        // This should revert because witness hash won't match signature
        vm.prank(facilitator);
        vm.expectRevert(); // Permit2 will revert due to invalid signature
        proxy.settle(permit, PAYMENT_AMOUNT, user, witnessMalicious, signature);
    }

    /// @notice Test partial payment (less than permitted amount)
    function test_Integration_PartialPayment() public {
        uint256 nonce = 0;
        uint256 deadline = block.timestamp + 1 hours;
        uint256 partialAmount = PAYMENT_AMOUNT / 2;

        ISignatureTransfer.PermitTransferFrom memory permit = ISignatureTransfer.PermitTransferFrom({
            permitted: ISignatureTransfer.TokenPermissions({
                token: address(token),
                amount: PAYMENT_AMOUNT
            }),
            nonce: nonce,
            deadline: deadline
        });

        x402Permit2Proxy.Witness memory witness = x402Permit2Proxy.Witness({
            to: recipient,
            validAfter: block.timestamp,
            extra: ""
        });

        bytes memory signature = _signPermitWitness(permit, witness, userPrivateKey);

        uint256 userBalanceBefore = token.balanceOf(user);
        uint256 recipientBalanceBefore = token.balanceOf(recipient);

        vm.prank(facilitator);
        proxy.settle(permit, partialAmount, user, witness, signature);

        // Verify only partial amount transferred
        assertEq(token.balanceOf(user), userBalanceBefore - partialAmount);
        assertEq(token.balanceOf(recipient), recipientBalanceBefore + partialAmount);
    }

    /// @notice Test that expired signature reverts
    function test_Integration_RevertWhen_SignatureExpired() public {
        uint256 nonce = 0;
        uint256 deadline = block.timestamp + 1 hours;

        ISignatureTransfer.PermitTransferFrom memory permit = ISignatureTransfer.PermitTransferFrom({
            permitted: ISignatureTransfer.TokenPermissions({
                token: address(token),
                amount: PAYMENT_AMOUNT
            }),
            nonce: nonce,
            deadline: deadline
        });

        x402Permit2Proxy.Witness memory witness = x402Permit2Proxy.Witness({
            to: recipient,
            validAfter: block.timestamp,
            extra: ""
        });

        bytes memory signature = _signPermitWitness(permit, witness, userPrivateKey);

        // Warp time past deadline
        vm.warp(deadline + 1);

        vm.prank(facilitator);
        vm.expectRevert(); // Permit2 will revert due to expired deadline
        proxy.settle(permit, PAYMENT_AMOUNT, user, witness, signature);
    }

    /// @notice Test with extra data in witness
    function test_Integration_PaymentWithExtraData() public {
        uint256 nonce = 0;
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory extraData = abi.encode("invoice-12345", "subscription-monthly");

        ISignatureTransfer.PermitTransferFrom memory permit = ISignatureTransfer.PermitTransferFrom({
            permitted: ISignatureTransfer.TokenPermissions({
                token: address(token),
                amount: PAYMENT_AMOUNT
            }),
            nonce: nonce,
            deadline: deadline
        });

        x402Permit2Proxy.Witness memory witness = x402Permit2Proxy.Witness({
            to: recipient,
            validAfter: block.timestamp,
            extra: extraData
        });

        bytes memory signature = _signPermitWitness(permit, witness, userPrivateKey);

        uint256 recipientBalanceBefore = token.balanceOf(recipient);

        vm.prank(facilitator);
        proxy.settle(permit, PAYMENT_AMOUNT, user, witness, signature);

        assertEq(token.balanceOf(recipient), recipientBalanceBefore + PAYMENT_AMOUNT);
    }

    /// @notice Test delayed payment with validAfter timestamp
    function test_Integration_DelayedPayment() public {
        uint256 nonce = 0;
        uint256 deadline = block.timestamp + 2 hours;
        uint256 validAfter = block.timestamp + 30 minutes;

        ISignatureTransfer.PermitTransferFrom memory permit = ISignatureTransfer.PermitTransferFrom({
            permitted: ISignatureTransfer.TokenPermissions({
                token: address(token),
                amount: PAYMENT_AMOUNT
            }),
            nonce: nonce,
            deadline: deadline
        });

        x402Permit2Proxy.Witness memory witness = x402Permit2Proxy.Witness({
            to: recipient,
            validAfter: validAfter,
            extra: ""
        });

        bytes memory signature = _signPermitWitness(permit, witness, userPrivateKey);

        // Try before validAfter - should revert
        vm.prank(facilitator);
        vm.expectRevert(
            abi.encodeWithSelector(
                x402Permit2Proxy.x402Permit2Proxy__PaymentTooEarly.selector,
                block.timestamp,
                validAfter
            )
        );
        proxy.settle(permit, PAYMENT_AMOUNT, user, witness, signature);

        // Warp to after validAfter
        vm.warp(validAfter);

        // Now should succeed
        uint256 recipientBalanceBefore = token.balanceOf(recipient);
        
        vm.prank(facilitator);
        proxy.settle(permit, PAYMENT_AMOUNT, user, witness, signature);

        assertEq(token.balanceOf(recipient), recipientBalanceBefore + PAYMENT_AMOUNT);
    }

    /*//////////////////////////////////////////////////////////////
                        HELPER FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /// @notice Sign a PermitTransferFrom with witness data
    function _signPermitWitness(
        ISignatureTransfer.PermitTransferFrom memory permit,
        x402Permit2Proxy.Witness memory witness,
        uint256 privateKey
    ) internal view returns (bytes memory) {
        // Hash the witness data
        bytes32 witnessHash = keccak256(
            abi.encode(
                proxy.WITNESS_TYPEHASH(),
                keccak256(witness.extra),
                witness.to,
                witness.validAfter
            )
        );

        // Create the combined typehash by concatenating stub + witness type string
        bytes32 typeHash = keccak256(
            abi.encodePacked(
                "PermitWitnessTransferFrom(TokenPermissions permitted,address spender,uint256 nonce,uint256 deadline,",
                proxy.WITNESS_TYPE_STRING()
            )
        );

        // Hash the token permissions
        bytes32 tokenPermissionsHash = keccak256(
            abi.encode(
                keccak256("TokenPermissions(address token,uint256 amount)"),
                permit.permitted.token,
                permit.permitted.amount
            )
        );

        // Create the struct hash
        bytes32 structHash = keccak256(
            abi.encode(
                typeHash,
                tokenPermissionsHash,
                address(proxy),
                permit.nonce,
                permit.deadline,
                witnessHash
            )
        );

        // Create the final EIP-712 message hash
        bytes32 msgHash = keccak256(
            abi.encodePacked(
                "\x19\x01",
                domainSeparator,
                structHash
            )
        );

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(privateKey, msgHash);
        return abi.encodePacked(r, s, v);
    }
}
