//+------------------------------------------------------------------+
//|                  GoldScalper AI V1                              |
//|                  XAUUSD M5 Scalping Robot                       |
//+------------------------------------------------------------------+
#property strict
#include <Trade/Trade.mqh>
CTrade trade;
//--- Trading settings
input double RiskPercent = 0.5;
input double RewardRatio = 2.0;
input int FastEMA = 20;
input int SlowEMA = 50;
input int RSIPeriod = 14;
input double MaxSpreadPoints = 50;
input int MagicNumber = 20261217;
//--- Indicator handles
int fastHandle, slowHandle, rsiHandle;
datetime lastBar = 0;
//+------------------------------------------------------------------+
int OnInit()
{
   fastHandle = iMA(_Symbol, PERIOD_M5, FastEMA, 0,
                    MODE_EMA, PRICE_CLOSE);
   slowHandle = iMA(_Symbol, PERIOD_M5, SlowEMA, 0,
                    MODE_EMA, PRICE_CLOSE);
   rsiHandle = iRSI(_Symbol, PERIOD_M5,
                    RSIPeriod, PRICE_CLOSE);
   if(fastHandle == INVALID_HANDLE ||
      slowHandle == INVALID_HANDLE ||
      rsiHandle == INVALID_HANDLE)
      return INIT_FAILED;
   trade.SetExpertMagicNumber(MagicNumber);
   return INIT_SUCCEEDED;
}
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   IndicatorRelease(fastHandle);
   IndicatorRelease(slowHandle);
   IndicatorRelease(rsiHandle);
}
//+------------------------------------------------------------------+
void OnTick()
{
   datetime currentBar = iTime(_Symbol, PERIOD_M5, 0);
   if(currentBar == lastBar)
      return;
   lastBar = currentBar;
   // Only trade Gold
   if(StringFind(_Symbol, "XAUUSD") != 0)
      return;
   // Avoid excessive spread
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   if(ask <= 0 || bid <= 0 || point <= 0)
      return;
   if((ask - bid) / point > MaxSpreadPoints)
      return;
   // One position at a time
   if(PositionSelect(_Symbol))
      return;
   double fast[], slow[], rsi[];
   ArraySetAsSeries(fast, true);
   ArraySetAsSeries(slow, true);
   ArraySetAsSeries(rsi, true);
   if(CopyBuffer(fastHandle, 0, 0, 3, fast) < 3)
      return;
   if(CopyBuffer(slowHandle, 0, 0, 3, slow) < 3)
      return;
   if(CopyBuffer(rsiHandle, 0, 0, 3, rsi) < 3)
      return;
   // Previous closed candles
   double open1 = iOpen(_Symbol, PERIOD_M5, 1);
   double close1 = iClose(_Symbol, PERIOD_M5, 1);
   double open2 = iOpen(_Symbol, PERIOD_M5, 2);
   double close2 = iClose(_Symbol, PERIOD_M5, 2);
   // Engulfing patterns
   bool bullishEngulfing =
      close2 < open2 &&
      close1 > open1 &&
      open1 <= close2 &&
      close1 >= open2;
   bool bearishEngulfing =
      close2 > open2 &&
      close1 < open1 &&
      open1 >= close2 &&
      close1 <= open2;
   bool buySignal =
      fast[1] > slow[1] &&
      rsi[1] > 50 &&
      rsi[1] < 70 &&
      bullishEngulfing;
   bool sellSignal =
      fast[1] < slow[1] &&
      rsi[1] < 50 &&
      rsi[1] > 30 &&
      bearishEngulfing;
   if(buySignal)
      OpenTrade(ORDER_TYPE_BUY);
   if(sellSignal)
      OpenTrade(ORDER_TYPE_SELL);
}
//+------------------------------------------------------------------+
void OpenTrade(ENUM_ORDER_TYPE type)
{
   double price, sl, tp;
   double atr = 0;
   int atrHandle = iATR(_Symbol, PERIOD_M5, 14);
   if(atrHandle == INVALID_HANDLE)
      return;
   double atrBuffer[];
   ArraySetAsSeries(atrBuffer, true);
   if(CopyBuffer(atrHandle, 0, 1, 1, atrBuffer) != 1)
   {
      IndicatorRelease(atrHandle);
      return;
   }
   atr = atrBuffer[0];
   IndicatorRelease(atrHandle);
   if(atr <= 0)
      return;
   double distance = atr * 1.5;
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(type == ORDER_TYPE_BUY)
   {
      price = ask;
      sl = price - distance;
      tp = price + distance * RewardRatio;
   }
   else
   {
      price = bid;
      sl = price + distance;
      tp = price - distance * RewardRatio;
   }
   double riskMoney =
      AccountInfoDouble(ACCOUNT_EQUITY) *
      RiskPercent / 100.0;
   double tickSize =
      SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double tickValue =
      SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   double volumeStep =
      SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double minLot =
      SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot =
      SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   if(tickSize <= 0 || tickValue <= 0 ||
      volumeStep <= 0 || minLot <= 0)
      return;
   double lossPerLot =
      (distance / tickSize) * tickValue;
   double lots = riskMoney / lossPerLot;
   lots = MathFloor(lots / volumeStep) * volumeStep;
   if(lots < minLot || lots > maxLot)
      return;
   int digits =
      (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   sl = NormalizeDouble(sl, digits);
   tp = NormalizeDouble(tp, digits);
   if(type == ORDER_TYPE_BUY)
      trade.Buy(lots, _Symbol, 0, sl, tp,
                "GoldScalper BUY");
   else
      trade.Sell(lots, _Symbol, 0, sl, tp,
                 "GoldScalper SELL");
}
//+------------------------------------------------------------------+
