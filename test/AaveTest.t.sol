//SPDX-License-Identifier:MIX
pragma solidity ^0.8.19;

import {Test} from "forge-std/Test.sol";
import {console} from "forge-std/console.sol";
import {IERC20} from "openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";
import {IPool, IPoolAddressesProvider} from "aave-v3-core/contracts/interfaces/IPool.sol"; 
// Note: Depending on your 'forge install' version, the IPoolAddressesProvider might need a separate import path.

contract AaveTest is Test{
    //Aave V3以太坊主网地址提供者 (正确地址)
    address constant Aave_Provide_Address=0x2f39d218133AFaB8F2B819B1066c7E434Ad94E9e;
    // WETH (Token 0): 18位小数 - 抵押品资产
    address constant WETH_ADDRESS=0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    //DAI(Token 1)-借款资产
    address constant Dai_Address=0x6B175474E89094C44Da98b954EedeAC495271d0F;

    IPool pool;//Aave合约的核心接口
    address internal constant USER = address(1337); // 定义一个虚拟用户地址来发起交易

    function setUp() public{
        // 使用Infura的公共端点
        vm.createSelectFork("https://ethereum.publicnode.com");

        IPoolAddressesProvider provider = IPoolAddressesProvider(Aave_Provide_Address);
        address poolAddress = provider.getPool(); 
        pool = IPool(poolAddress); // 实例化 Pool 接口

        // 3. 资助用户 (USER) - Foundry 作弊码
        // 确保用户有 WETH 作为抵押品
        // 分配 10 WETH 给虚拟用户
        deal(WETH_ADDRESS, USER, 10 ether); 
        // 确保用户有 ETH 支付 Gas (虽然在本地是免费的，但模拟交易需要余额)
        vm.deal(USER, 1 ether);
    }

    function testDepositAndBorrow() public{//在test模式中，test必须小写开头
        uint256 depositamount=1 ether;//期待存入1Eth
        uint256 borrowamount=500 ether;//期待借出500DAI (降低借款金额，避免超过抵押率限制)

        vm.startPrank(USER);//切换成user用户身份

        IERC20(WETH_ADDRESS).approve(address(pool),depositamount);//授权允许从钱包里拿出eth
        console.log("User approved Aave Pool for WETH spending.");

        // --- 存款 (Deposit) ---
        // deposit(asset, amount, onBehalfOf, referralCode)
        // onBehalfOf: USER (代表自己存)
        pool.deposit(WETH_ADDRESS, depositamount, USER, 0);
        console.log("Deposited 1 WETH as collateral.");

        uint256 ETHDepositAfterAmount=IERC20(WETH_ADDRESS).balanceOf(USER);//获取存款后的ETH余额
        assertEq(ETHDepositAfterAmount, 9 ether, "WETH balance did not decrease correctly.");//验证余额

        // --- 借款 (Borrow) ---
        // 借出 DAI，选择可变利率 (2) - Aave V3默认使用可变利率 如果是1，就是稳定利率
        uint256 interestRateMode = 2; // 2 = Variable (Aave V3推荐)
        // borrow(asset, amount, interestRateMode, referralCode, onBehalfOf)
        pool.borrow(
            Dai_Address,
            borrowamount,
            interestRateMode,
            0, // Referral code
            USER // onBehalfOf
        );
        console.log("User successfully borrowed 1000 DAI.");

        // --- 验证借款后的 DAI 余额 ---
        uint256 daiBalanceAfterBorrow = IERC20(Dai_Address).balanceOf(USER);
        // 断言用户获得了近似借款数量的 DAI
        assertApproxEqAbs(daiBalanceAfterBorrow, borrowamount, 1 ether, "DAI output incorrect.");
        console.log("User final DAI Balance:", daiBalanceAfterBorrow);

        vm.stopPrank(); // 停止模拟 USER 身份
    }
}